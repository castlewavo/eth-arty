import struct
import zlib
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, ReadOnly, Timer

LOCAL_MAC = bytes.fromhex("020000000001")
LOCAL_IP = bytes([192, 168, 10, 2])

HOST_MAC = bytes.fromhex("020000000002")
HOST_IP = bytes([192, 168, 10, 1])

BROADCAST = b"\xff" * 6
PREAMBLE = b"\x55" * 7 + b"\xd5"

def checksum(data):
    if len(data) % 2:
        data += b"\x00"
    total = sum(int.from_bytes(data[i:i+2], "big") for i in range(0, len(data), 2))
    while total >> 16:
        total = (total & 0xFFFF) + (total >> 16)
    return (~total) & 0xFFFF

def ipv4_packet(src_ip, dst_ip, protocol, payload):
    header = struct.pack(
        "!BBHHHBBH4s4s",
        0x45,               # Version and IHL
        0,                  # DSCP/ECN
        20 + len(payload),  # Total length
        0,                  # Identification
        0x4000,             # Don't fragment
        64,                 # TTL
        protocol,
        0,                  # Checksum placeholder
        src_ip,
        dst_ip
    )
    csum = checksum(header)
    header = (header[:10] + struct.pack("!H", csum) + header[12:])
    return header + payload


def icmp_message(msg_type, data, corrupt_checksum=False):
    message = struct.pack(
        "!BBHHH",
        msg_type,
        0,       # Code
        0,       # Checksum placeholder
        0x1234,  # Identifier
        1        # Sequence number
    ) + data
    csum = checksum(message)
    if corrupt_checksum:
        csum ^= 0x0001
    return (message[:2] + struct.pack("!H", csum) + message[4:])

def icmp_request(data, corrupt_checksum=False):
    icmp = icmp_message(8, data, corrupt_checksum)
    ip = ipv4_packet(HOST_IP, LOCAL_IP, 1, icmp)
    return ethernet_frame(LOCAL_MAC, HOST_MAC, 0x0800, ip)

def expected_icmp_reply(data):
    icmp = icmp_message(0, data)
    ip = ipv4_packet(LOCAL_IP, HOST_IP, 1, icmp)
    return ethernet_frame(HOST_MAC, LOCAL_MAC, 0x0800, ip)

def ethernet_frame(dst, src, eth_type, payload):
    frame = dst + src + struct.pack("!H", eth_type) + payload
    return frame.ljust(60, b"\x00")

def add_fcs(frame):
    return frame + struct.pack("<I", zlib.crc32(frame))

def arp_request(target_ip=LOCAL_IP, sender_mac=HOST_MAC, sender_ip=HOST_IP):
    payload = (struct.pack("!HHBBH", 1, 0x0800, 6, 4, 1) + sender_mac + sender_ip + b"\x00" * 6 + target_ip)
    return ethernet_frame(BROADCAST, sender_mac, 0x0806, payload)

def expected_arp_reply(sender_mac=HOST_MAC, sender_ip=HOST_IP):
    payload = (struct.pack("!HHBBH", 1, 0x0800, 6, 4, 2) + LOCAL_MAC + LOCAL_IP + sender_mac+ sender_ip)
    return ethernet_frame(sender_mac, LOCAL_MAC, 0x0806, payload)

async def setup(dut):
    dut.rx_rst.value = 1
    dut.tx_rst.value = 1
    dut.mii_rxd.value = 0
    dut.mii_rx_dv.value = 0
    dut.mii_rx_er.value = 0
    Clock(dut.rx_clk, 40, unit="ns").start()
    Clock(dut.tx_clk, 40, unit="ns").start()
    await Timer(400, unit="ns")

    await FallingEdge(dut.rx_clk)
    dut.rx_rst.value = 0
    dut.tx_rst.value = 0

    await Timer(400, unit="ns")

async def send_frame(dut, frame, corrupt_fcs=False):

    wire = PREAMBLE + add_fcs(frame)
    if corrupt_fcs:
        wire = wire[:-1] + bytes([wire[-1] ^ 0x01])
    for byte in wire:
        # MII transmits the low nibble first
        for nibble in (byte & 0x0F, byte >> 4):
            await FallingEdge(dut.rx_clk)
            dut.mii_rx_dv.value = 1
            dut.mii_rxd.value = nibble

    await FallingEdge(dut.rx_clk)

    dut.mii_rx_dv.value = 0
    dut.mii_rxd.value = 0

    # Interframe gap: 96 bit times = 24 MII cycles
    for _ in range(24):
        await RisingEdge(dut.rx_clk)

async def monitor_tx(dut, frames):

    nibbles = []
    while True:
        await RisingEdge(dut.tx_clk)
        await ReadOnly()

        if int(dut.mii_tx_en.value):
            nibbles.append(int(dut.mii_txd.value))
        elif nibbles:
            assert len(nibbles) % 2 == 0

            frame = bytes(nibbles[i] | (nibbles[i + 1] << 4) for i in range(0, len(nibbles), 2))

            frames.append(frame)
            nibbles.clear()

def check_reply(received, expected):

    assert received[:8] == PREAMBLE, "Invalid preamble"
    frame = received[8:-4]
    fcs = received[-4:]
    assert len(frame) == len(expected), "Invalid Ethernet frame length"

    assert frame == expected, (
        f"Frame mismatch\n"
        f"Received: {frame.hex()}\n"
        f"Expected: {expected.hex()}"
    )
    assert fcs == struct.pack("<I", zlib.crc32(frame)), ("Invalid FCS")

@cocotb.test()
async def test_valid_arp_request(dut):

    await setup(dut)

    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    await send_frame(dut, arp_request())
    await Timer(100, unit="us")
    assert len(frames) == 1, "Expected exactly one reply"

    check_reply(frames[0], expected_arp_reply())

@cocotb.test()
async def test_wrong_target_ip(dut):

    await setup(dut)

    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    await send_frame(dut,arp_request(target_ip=bytes([192, 168, 10, 99])))
    await Timer(100, unit="us")
    assert len(frames) == 0, "Unexpected ARP reply"

    # Verify recovery after discarding request
    await send_frame(dut, arp_request())
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_arp_reply())


@cocotb.test()
async def test_ipv4_discard(dut):

    await setup(dut)

    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    payload = bytes.fromhex("45000014000000004001e57e" "c0a80a01c0a80a02")

    frame = ethernet_frame(LOCAL_MAC, HOST_MAC, 0x0800, payload)

    await send_frame(dut, frame)
    await Timer(100, unit="us")
    assert len(frames) == 0, "Unexpected IPv4 response"

    # Verify recovery after discarding IPv4
    await send_frame(dut, arp_request())

    await Timer(100, unit="us")

    assert len(frames) == 1
    check_reply(frames[0], expected_arp_reply())


@cocotb.test()
async def test_corrupted_fcs(dut):

    await setup(dut)

    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    await send_frame(dut, arp_request(), corrupt_fcs=True)

    await Timer(100, unit="us")

    assert len(frames) == 0, ("Corrupted frame should have been discarded")

    # Verify recovery after a corrupted frame
    await send_frame(dut, arp_request())
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_arp_reply())

@cocotb.test()
async def test_consecutive_requests(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    hosts = [(bytes.fromhex("020000000002"), bytes([192, 168, 10, 1])),
             (bytes.fromhex("020000000003"), bytes([192, 168, 10, 3])),]

    for mac, ip in hosts:
        await send_frame(dut, arp_request(sender_mac=mac, sender_ip=ip))

    await Timer(100, unit="us")
    assert len(frames) == len(hosts)
    for received, (mac, ip) in zip(frames, hosts):
        check_reply(received, expected_arp_reply(sender_mac=mac, sender_ip=ip))

@cocotb.test()
async def test_icmp_echo(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    data = bytes(range(56))
    await send_frame(dut, icmp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_icmp_reply(data))

@cocotb.test()
async def test_icmp_odd_length(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    data = b"HELLO"

    await send_frame(dut, icmp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1

    check_reply(frames[0], expected_icmp_reply(data))

@cocotb.test()
async def test_icmp_bad_checksum(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))

    data = bytes(range(56))

    await send_frame(dut, icmp_request(data, corrupt_checksum=True))
    await Timer(100, unit="us")
    assert len(frames) == 0, "Invalid ICMP accepted"

    # Verify recovery
    await send_frame(dut, icmp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1

    check_reply(frames[0], expected_icmp_reply(data))

LOCAL_PORT = 5000
HOST_PORT = 12345

def udp_datagram(src_port, dst_port, data, src_ip, dst_ip, enable_checksum=True, length_override=None):
    length = 8 + len(data)
    if length_override is not None:
        length = length_override

    datagram = struct.pack("!HHHH", src_port, dst_port, length, 0) + data

    if enable_checksum:
        pseudo_header = struct.pack("!4s4sBBH", src_ip, dst_ip, 0, 17, length)
        csum = checksum(pseudo_header + datagram)

        if csum == 0:
            csum = 0xFFFF
        datagram = (datagram[:6] + struct.pack("!H", csum) + datagram[8:])

    return datagram


def udp_request(data, dst_port=LOCAL_PORT, length_override=None):
    udp = udp_datagram(
        HOST_PORT,
        dst_port,
        data,
        HOST_IP,
        LOCAL_IP,
        length_override=length_override
    )
    ip = ipv4_packet(HOST_IP, LOCAL_IP, 17, udp)
    return ethernet_frame(LOCAL_MAC, HOST_MAC, 0x0800, ip)


def expected_udp_reply(data):
    udp = udp_datagram(
        LOCAL_PORT,
        HOST_PORT,
        data,
        LOCAL_IP,
        HOST_IP,
        enable_checksum=False
    )
    ip = ipv4_packet(LOCAL_IP, HOST_IP, 17, udp)
    return ethernet_frame(HOST_MAC, LOCAL_MAC, 0x0800, ip)

@cocotb.test()
async def test_udp_echo(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))
    data = b"HELLO"
    await send_frame(dut, udp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_udp_reply(data))

@cocotb.test()
async def test_udp_wrong_port(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))
    data = b"HELLO"
    await send_frame(dut, udp_request(data, dst_port=5001))
    await Timer(100, unit="us")
    assert len(frames) == 0, "Unexpected UDP reply"
    # Verify recovery
    await send_frame(dut, udp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_udp_reply(data))

@cocotb.test()
async def test_udp_max_payload(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))
    data = bytes(i % 256 for i in range(1472))
    await send_frame(dut, udp_request(data))
    await Timer(500, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_udp_reply(data))

@cocotb.test()
async def test_udp_invalid_length(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))
    data = b"HELLO"
    # Actual UDP length is 13 bytes, declared length is 20
    await send_frame(dut,udp_request(data, length_override=20))
    await Timer(100, unit="us")
    assert len(frames) == 0, "Invalid UDP length accepted"
    # Verify recovery
    await send_frame(dut, udp_request(data))
    await Timer(100, unit="us")
    assert len(frames) == 1
    check_reply(frames[0], expected_udp_reply(data))

@cocotb.test()
async def test_mixed_traffic(dut):
    await setup(dut)
    frames = []
    cocotb.start_soon(monitor_tx(dut, frames))
    icmp_data = bytes(range(56))
    udp_data = b"HELLO"
    await send_frame(dut, arp_request())
    await send_frame(dut, icmp_request(icmp_data))
    await send_frame(dut, udp_request(udp_data))
    await Timer(200, unit="us")
    assert len(frames) == 3
    expected = [expected_arp_reply(),expected_icmp_reply(icmp_data), expected_udp_reply(udp_data)]
    # Arbitration may change the reply order
    for received in frames:
        frame = received[8:-4]
        assert frame in expected, "Unexpected reply"
        check_reply(received, frame)
        expected.remove(frame)
    assert len(expected) == 0

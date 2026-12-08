import cocotb
import random
import zlib
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ReadOnly

PREAMBLE = b"\x55" * 7 + b"\xD5"

def build_frame(data):
    fcs = zlib.crc32(data).to_bytes(4, "little")
    return PREAMBLE + data + fcs

def bytes_to_nibbles(data):
    nibbles = []
    for byte in data:
        nibbles.append(byte & 0x0F)
        nibbles.append(byte >> 4)
    return nibbles

@cocotb.test()
async def test_mac_rx(dut):
    rng = random.Random(42)

    dut.rst.value = 1
    dut.mii_rxd.value = 0
    dut.mii_rx_dv.value = 0
    dut.mii_rx_er.value = 0
    dut.m_axis_tready.value = 1
    Clock(dut.clk, 40, unit="ns").start()

    for _ in range(2):
        await RisingEdge(dut.clk)

    received = []

    async def cycle(nibble=0, dv=0, error=0):

        await FallingEdge(dut.clk)
        dut.rst.value = 0
        dut.mii_rxd.value = nibble
        dut.mii_rx_dv.value = dv
        dut.mii_rx_er.value = error

        await Timer(1, unit="ns")
        await ReadOnly()

        valid = int(dut.m_axis_tvalid.value)
        ready = int(dut.m_axis_tready.value)

        if valid and ready:
            received.append((int(dut.m_axis_tdata.value), int(dut.m_axis_tlast.value), int(dut.m_axis_tuser.value)))

        await RisingEdge(dut.clk)

    # Send complete MII transmission
    async def send_frame(nibbles, error_at=None):
        for i, nibble in enumerate(nibbles):
            await cycle(nibble=nibble, dv=1, error=int(i == error_at))
        # End reception
        for _ in range(24):
            await cycle()

    # Check received AXI-stream transfers
    def check_frame(expected_data, expected_error=0):

        actual_data = bytes(x[0] for x in received)
        assert actual_data == expected_data, ("Frame data mismatch")

        assert len(received) == len(expected_data)

        for i, (_, last, user) in enumerate(received):
            final_byte = (i == len(received) - 1)
            assert last == int(final_byte), ("Incorrect tlast")

            assert user == (expected_error if final_byte else 0), "Incorrect tuser"

        received.clear()

    # TEST 1: Valid frames

    for length in [60, 61, 128, 512, 1514]:
        data = rng.randbytes(length)
        await send_frame(bytes_to_nibbles(build_frame(data)))

        check_frame(data)
        dut._log.info(f"Valid frame: {length} bytes - PASS")

    # TEST 2: Corrupted FCS

    data = rng.randbytes(60)
    frame = bytearray(build_frame(data))
    frame[-1] ^= 0x01

    await send_frame(bytes_to_nibbles(frame))
    check_frame(data, expected_error=1)
    dut._log.info("Corrupted FCS - PASS")

    # TEST 3: PHY reception error

    data = rng.randbytes(60)

    await send_frame(bytes_to_nibbles(build_frame(data)),error_at=30)

    check_frame(data, expected_error=1)
    dut._log.info("PHY error - PASS")

    # TEST 4: Undersized frame

    data = rng.randbytes(20)

    await send_frame(bytes_to_nibbles(build_frame(data)))

    check_frame(data, expected_error=1)
    dut._log.info("Undersized frame - PASS")

    # TEST 5: Oversized frame

    data = rng.randbytes(1515)

    await send_frame(bytes_to_nibbles(build_frame(data)))

    check_frame(data, expected_error=1)
    dut._log.info("Oversized frame - PASS")

    # TEST 6: Extremely short frame

    frame = PREAMBLE + b"\x12\x34\x56"

    await send_frame(bytes_to_nibbles(frame))
    assert not received

    dut._log.info("Extremely short frame - PASS")

    # TEST 7: Invalid preamble

    data = rng.randbytes(60)

    frame = bytearray(build_frame(data))
    frame[0] = 0x00

    await send_frame(bytes_to_nibbles(frame))
    assert not received

    dut._log.info("Invalid preamble - PASS")

    # TEST 8: Incomplete final byte

    data = rng.randbytes(60)
    nibbles = bytes_to_nibbles(build_frame(data))
    nibbles.append(0xA)

    await send_frame(nibbles)

    check_frame(data, expected_error=1)
    dut._log.info("Incomplete final byte - PASS")

    # TEST 9: Recovery after errors

    data = rng.randbytes(60)

    await send_frame(bytes_to_nibbles(build_frame(data)))

    check_frame(data)
    dut._log.info("Recovery after errors - PASS")


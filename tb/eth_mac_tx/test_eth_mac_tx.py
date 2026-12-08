import cocotb
import zlib
import random
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ReadOnly

def expected_frame(frame):
    padded = frame.ljust(60, b"\x00")
    fcs = zlib.crc32(padded).to_bytes(4, "little")
    return b"\x55" * 7 + b"\xD5" + padded + fcs

def nibbles_to_bytes(nibbles):
    assert len(nibbles) % 2 == 0, "Incomplete byte"
    return bytes(
        nibbles[i] | (nibbles[i + 1] << 4)
        for i in range(0, len(nibbles), 2)
    )

@cocotb.test()
async def test_mac_tx(dut):
    rng = random.Random(42)
    lengths = [14, 59, 60, 61, 1514]

    frames = [
        rng.randbytes(length)
        for length in lengths
    ]

    expected = [
        expected_frame(frame)
        for frame in frames
    ]

    # Init
    dut.rst.value = 1
    dut.s_axis_tdata.value = 0
    dut.s_axis_tvalid.value = 0
    dut.s_axis_tlast.value = 0

    # 25 MHz MII clk
    Clock(dut.clk, 40, unit="ns").start()

    for _ in range(2):
        await RisingEdge(dut.clk)

    tx_frame = 0
    tx_byte = 0
    rx_frame = 0
    rx_nibbles = []
    idle_cycles = 0

    # Timeout
    max_cycles = 10000

    for cycle in range(max_cycles):
        await FallingEdge(dut.clk)
        dut.rst.value = 0

        if tx_frame < len(frames):
            frame = frames[tx_frame]
            dut.s_axis_tvalid.value = 1
            dut.s_axis_tdata.value = frame[tx_byte]
            dut.s_axis_tlast.value = int(tx_byte == len(frame) - 1)
        else:
            dut.s_axis_tvalid.value = 0
            dut.s_axis_tlast.value = 0

        await Timer(1, unit="ns")
        await ReadOnly()
        handshake = (int(dut.s_axis_tvalid.value) and int(dut.s_axis_tready.value))

        tx_en = int(dut.mii_tx_en.value)
        txd = int(dut.mii_txd.value)

        await RisingEdge(dut.clk)
        if handshake:
            tx_byte += 1
            if tx_byte == len(frames[tx_frame]):
                tx_frame += 1
                tx_byte = 0

        if tx_en:
            if not rx_nibbles:
                if rx_frame > 0:
                    assert idle_cycles >= 24, (f"IFG too short: {idle_cycles}")
                idle_cycles = 0
            rx_nibbles.append(txd)
        else:
            if rx_nibbles:

                actual = nibbles_to_bytes(rx_nibbles)
                assert rx_frame < len(expected), ("Unexpected extra frame")
                reference = expected[rx_frame]

                assert len(actual) == len(reference), (
                    f"Frame {rx_frame}: length mismatch. "
                    f"Expected {len(reference)}, "
                    f"got {len(actual)}"
                )

                assert actual == reference, (
                    f"Frame {rx_frame}: data mismatch\n"
                    f"Expected: {reference.hex()}\n"
                    f"Actual:   {actual.hex()}"
                )

                dut._log.info(
                    f"Frame {rx_frame}: "
                    f"{lengths[rx_frame]} input bytes, "
                    f"{len(actual)} transmitted bytes - PASS"
                )

                rx_frame += 1
                rx_nibbles = []
                idle_cycles = 0

            idle_cycles += 1

        if rx_frame == len(frames):
            assert tx_frame == len(frames)
            break

    assert rx_frame == len(frames), (f"Timeout: received only {rx_frame} frames")


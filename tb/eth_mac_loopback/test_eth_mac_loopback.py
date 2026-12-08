import cocotb
import random
from cocotb.clock import Clock
from cocotb.triggers import (RisingEdge, FallingEdge, Timer, ReadOnly)

@cocotb.test()
async def test_loopback(dut):
    rng = random.Random(42)
    frames = [rng.randbytes(n) for n in [14, 59, 60, 61, 1514]]

    expected = [frame.ljust(60, b"\x00") for frame in frames]

    dut.rst.value = 1
    dut.s_axis_tdata.value = 0
    dut.s_axis_tvalid.value = 0
    dut.s_axis_tlast.value = 0
    dut.m_axis_tready.value = 1

    Clock(dut.clk, 40, unit="ns").start()

    for _ in range(2):
        await RisingEdge(dut.clk)

    tx_frame = 0
    tx_byte = 0
    rx_frame = 0
    received = bytearray()

    for cycle in range(10000):
        await FallingEdge(dut.clk)
        dut.rst.value = 0

        # AXIS source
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

        # AXIS monitor
        tx_handshake = (int(dut.s_axis_tvalid.value) and int(dut.s_axis_tready.value))
        rx_handshake = (int(dut.m_axis_tvalid.value) and int(dut.m_axis_tready.value))

        if rx_handshake:
            assert rx_frame < len(expected)
            received.append(int(dut.m_axis_tdata.value))

            assert int(dut.m_axis_tuser.value) == 0, ("RX MAC detected a frame error")
            assert len(received) <= len(expected[rx_frame])

            last = int(dut.m_axis_tlast.value)

            assert last == int(len(received) == len(expected[rx_frame])), "Incorrect tlast"
            if last:
                assert received == expected[rx_frame], (f"Frame {rx_frame}: data mismatch")

                dut._log.info(
                    f"Frame {rx_frame}: "
                    f"{len(frames[rx_frame])} TX bytes, "
                    f"{len(received)} RX bytes - PASS"
                )

                rx_frame += 1
                received.clear()

        await RisingEdge(dut.clk)

        if tx_handshake:
            tx_byte += 1
            if tx_byte == len(frames[tx_frame]):
                tx_frame += 1
                tx_byte = 0

        if rx_frame == len(frames):
            break

    assert tx_frame == len(frames)
    assert rx_frame == len(frames)


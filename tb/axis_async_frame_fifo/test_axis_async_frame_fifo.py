import cocotb
import random

from cocotb.clock import Clock
from cocotb.triggers import (RisingEdge, FallingEdge, Timer, ReadOnly)

@cocotb.test()
async def test_frame_fifo(dut):
    rng = random.Random(42)

    dut.s_axis_rst.value = 1
    dut.m_axis_rst.value = 1

    dut.s_axis_tvalid.value = 0
    dut.s_axis_tdata.value = 0
    dut.s_axis_tlast.value = 0
    dut.s_axis_tuser.value = 0
    dut.m_axis_tready.value = 0

    # Independent asynchronous clocks
    Clock(dut.s_axis_clk, 40, unit="ns").start()
    Clock(dut.m_axis_clk, 34, unit="ns").start()

    await Timer(201, unit="ns")

    dut.s_axis_rst.value = 0
    dut.m_axis_rst.value = 0

    received = []
    pending = bytearray()

    allow_read = True
    random_stalls = False

    # AXIS monitor
    async def monitor():
        stalled = None
        while True:
            await FallingEdge(dut.m_axis_clk)
            ready = allow_read and (not random_stalls or rng.random() > 0.3)
            dut.m_axis_tready.value = int(ready)

            await Timer(1, unit="ns")
            await ReadOnly()

            valid = int(dut.m_axis_tvalid.value)
            if valid:
                word = (
                    int(dut.m_axis_tdata.value),
                    int(dut.m_axis_tlast.value),
                    int(dut.m_axis_tuser.value)
                )

                if stalled is not None:
                    assert word == stalled
                assert word[2] == 0
                if ready:
                    pending.append(word[0])
                    if word[1]:
                        received.append(bytes(pending))
                        pending.clear()
                    stalled = None
                else:
                    stalled = word
            else:
                assert stalled is None, ("tvalid dropped during backpressure")
            await RisingEdge(dut.m_axis_clk)
    cocotb.start_soon(monitor())

    # AXIS frame driver
    async def send(data, bad=False, last=True, expect_drop=False):
        for i, byte in enumerate(data):
            await FallingEdge(dut.s_axis_clk)
            final = last and i == len(data)-1
            dut.s_axis_tvalid.value = 1
            dut.s_axis_tdata.value = byte
            dut.s_axis_tlast.value = int(final)
            dut.s_axis_tuser.value = int(final and bad)
            await RisingEdge(dut.s_axis_clk)
            await ReadOnly()
            assert int(dut.s_axis_drop.value) == int(final and expect_drop)
        await FallingEdge(dut.s_axis_clk)
        dut.s_axis_tvalid.value = 0
        dut.s_axis_tlast.value = 0
        dut.s_axis_tuser.value = 0

    async def idle(cycles=10):
        for _ in range(cycles):
            await RisingEdge(dut.s_axis_clk)

    async def wait_frames(count):
        for _ in range(10000):
            await RisingEdge(dut.m_axis_clk)
            if len(received) >= count:
                return
        assert False, "Reception timeout"

    # TEST 1: No output before frame commit
    data = rng.randbytes(60)

    await send(data[:30], last=False)
    await idle(20)
    assert not received
    assert not pending
    await send(data[30:])
    await wait_frames(1)
    assert received == [data]

    dut._log.info("Complete-frame buffering - PASS")
    await idle()

    # TEST 2: Invalid frame rejection
    await send(rng.randbytes(60), bad=True, expect_drop=True)
    await idle(20)

    assert received == [data]
    assert not pending

    dut._log.info("Corrupted-frame rejection - PASS")

    # TEST 3: Oversized frame rejection
    await send(rng.randbytes(1515), expect_drop=True)
    await idle(20)

    assert received == [data]
    assert not pending

    dut._log.info("Oversized-frame rejection - PASS")

    # TEST 4: FIFO overflow
    allow_read = False

    await idle()

    frame_a = rng.randbytes(60)
    frame_b = rng.randbytes(128)
    frame_c = rng.randbytes(60)

    await send(frame_a)
    await send(frame_b)
    await send(frame_c, expect_drop=True)

    allow_read = True

    await wait_frames(3)
    await idle(20)

    assert received == [data, frame_a, frame_b]
    assert not pending

    dut._log.info("Overflow handling - PASS")

    # TEST 5: Randomized backpressure and wraparound
    random_stalls = True
    expected = received.copy()

    for length in [60, 61, 128, 512, 1514] * 4:
        frame = rng.randbytes(length)
        expected.append(frame)

        await send(frame)
        await wait_frames(len(expected))
        await idle()
        assert received == expected

    await idle(20)
    assert not pending

    dut._log.info("Backpressure and pointer wraparound - PASS")

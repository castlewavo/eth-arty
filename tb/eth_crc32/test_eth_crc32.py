import cocotb
import zlib
import random

from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, ReadOnly

@cocotb.test()
async def test_eth_crc32_fixed(dut):

    # Init
    dut.rst.value = 1
    dut.crc_init.value = 0
    dut.data_valid.value = 0
    dut.data_in.value = 0

    # 100 MHz clock
    Clock(dut.clk, 10, unit="ns").start()

    # Rst
    #await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.rst.value = 0

    # Init CRC
    dut.crc_init.value = 1
    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.crc_init.value = 0

    # Test data
    data = b"123456789"
    expected_crc = 0

    for byte in data:
        dut.data_in.value = byte
        dut.data_valid.value = 1

        #reference
        expected_crc = zlib.crc32(bytes([byte]), expected_crc)

        await RisingEdge(dut.clk)
        await ReadOnly()

        actual_crc = int(dut.crc_out.value)
        dut._log.info(
            f"Byte: {byte:02X} | "
            f"Expected: {expected_crc:08X} | "
            f"Actual: {actual_crc:08X}"
        )

        assert actual_crc == expected_crc, (
            f"CRC mismatch: expected {expected_crc:08X}, "
            f"got {actual_crc:08X}"
        )

        await FallingEdge(dut.clk)

    dut.data_valid.value = 0
    assert int(dut.crc_out.value) == 0xCBF43926


@cocotb.test()
async def test_eth_crc32_random(dut):

    rng = random.Random(42)

    dut.rst.value = 1
    dut.crc_init.value = 0
    dut.data_valid.value = 0
    dut.data_in.value = 0

    Clock(dut.clk, 10, unit="ns").start()

    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.rst.value = 0

    for frame_idx in range(100):

        # random frame contents
        length = rng.randint(60, 1514)
        data = rng.randbytes(length)

        dut.crc_init.value = 1
        dut.data_valid.value = 0

        await RisingEdge(dut.clk)
        await ReadOnly()
        assert int(dut.crc_out.value) == 0
        await FallingEdge(dut.clk)

        dut.crc_init.value = 0
        expected_crc = 0

        for byte in data:

            #random idle cycles
            for _ in range(rng.randint(0, 3)):

                dut.data_valid.value = 0
                dut.data_in.value = rng.randint(0, 255)

                await RisingEdge(dut.clk)
                await ReadOnly()
                assert int(dut.crc_out.value) == expected_crc, ("CRC changed during idle cycle")
                await FallingEdge(dut.clk)

            dut.data_valid.value = 1
            dut.data_in.value = byte
            expected_crc = zlib.crc32(bytes([byte]), expected_crc)

            await RisingEdge(dut.clk)
            await ReadOnly()
            assert int(dut.crc_out.value) == expected_crc, (f"CRC mismatch in frame {frame_idx}")
            await FallingEdge(dut.clk)

        assert int(dut.crc_out.value) == zlib.crc32(data)
        dut._log.info(f"Frame {frame_idx}: {length} bytes - PASS")

    dut.data_valid.value = 0


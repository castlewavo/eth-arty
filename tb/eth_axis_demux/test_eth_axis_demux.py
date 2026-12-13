import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer

async def reset(dut):
    dut.rst.value = 1
    dut.s_hdr_valid.value = 0
    dut.s_axis_tvalid.value = 0
    dut.s_axis_tlast.value = 0

    dut.arp_hdr_ready.value = 1
    dut.ip_hdr_ready.value = 1
    dut.arp_axis_tready.value = 1
    dut.ip_axis_tready.value = 1

    for _ in range(5):
        await RisingEdge(dut.clk)

    await FallingEdge(dut.clk)
    dut.rst.value = 0

async def send_frame(dut, eth_type, payload, target):
    await FallingEdge(dut.clk)

    dut.s_hdr_dest_mac.value = 0x020000000001
    dut.s_hdr_src_mac.value = 0x020000000002
    dut.s_hdr_eth_type.value = eth_type
    dut.s_hdr_valid.value = 1

    await Timer(1, unit="ns")

    assert int(dut.s_hdr_ready.value) == 1
    assert int(dut.arp_hdr_valid.value) == (target == "arp")
    assert int(dut.ip_hdr_valid.value) == (target == "ip")

    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)

    dut.s_hdr_valid.value = 0

    for i, byte in enumerate(payload):
        last = int(i == len(payload) - 1)

        dut.s_axis_tdata.value = byte
        dut.s_axis_tvalid.value = 1
        dut.s_axis_tlast.value = last

        await Timer(1, unit="ns")

        assert int(dut.s_axis_tready.value) == 1

        assert int(dut.arp_axis_tvalid.value) == (target == "arp")
        assert int(dut.ip_axis_tvalid.value) == (target == "ip")

        if target is not None:
            data = getattr(dut, f"{target}_axis_tdata")
            tlast = getattr(dut, f"{target}_axis_tlast")

            assert int(data.value) == byte
            assert int(tlast.value) == last

        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)

    dut.s_axis_tvalid.value = 0
    dut.s_axis_tlast.value = 0


@cocotb.test()
async def test_routing(dut):
    cocotb.start_soon(
        Clock(dut.clk, 10, unit="ns").start()
    )

    await reset(dut)

    await send_frame(dut, 0x0806, b"ARP", "arp")
    await send_frame(dut, 0x0800, b"IPv4", "ip")
    await send_frame(dut, 0x86DD, b"DROP", None)

    # Verify recovery after dropping a frame
    await send_frame(dut, 0x0806, b"ARP", "arp")

@cocotb.test()
async def test_backpressure(dut):
    cocotb.start_soon(
        Clock(dut.clk, 10, unit="ns").start()
    )

    await reset(dut)
    await FallingEdge(dut.clk)

    dut.s_hdr_eth_type.value = 0x0800
    dut.s_hdr_dest_mac.value = 0x020000000001
    dut.s_hdr_src_mac.value = 0x020000000002
    dut.s_hdr_valid.value = 1

    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)

    dut.s_hdr_valid.value = 0

    dut.ip_axis_tready.value = 0
    dut.s_axis_tvalid.value = 1
    dut.s_axis_tdata.value = 0xAB
    dut.s_axis_tlast.value = 1

    for _ in range(5):
        await Timer(1, unit="ns")

        assert int(dut.s_axis_tready.value) == 0
        assert int(dut.ip_axis_tvalid.value) == 1
        assert int(dut.ip_axis_tdata.value) == 0xAB
        assert int(dut.ip_axis_tlast.value) == 1
        assert int(dut.s_hdr_ready.value) == 0

        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)

    dut.ip_axis_tready.value = 1

    await Timer(1, unit="ns")
    assert int(dut.s_axis_tready.value) == 1

    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)

    dut.s_axis_tvalid.value = 0
    dut.s_axis_tlast.value = 0

    # Verify recovery
    await send_frame(dut, 0x0806, b"ARP", "arp")

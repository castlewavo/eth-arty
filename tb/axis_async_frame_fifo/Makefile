SIM = ghdl
TOPLEVEL_LANG = vhdl

VHDL_SOURCES = $(abspath ../../rtl/common/axis_async_frame_fifo.vhd)

COCOTB_TOPLEVEL = axis_async_frame_fifo
COCOTB_TEST_MODULES = test_axis_async_frame_fifo

EXTRA_ARGS += --std=08
SIM_ARGS += --vcd=wave.vcd

include $(shell cocotb-config --makefiles)/Makefile.sim

SIM = ghdl
TOPLEVEL_LANG = vhdl

VHDL_SOURCES = $(PWD)/../../rtl/network/eth_axis_demux.vhd

TOPLEVEL = eth_axis_demux
COCOTB_TEST_MODULES = test_eth_axis_demux

GHDL_ARGS += --std=08

include $(shell cocotb-config --makefiles)/Makefile.sim

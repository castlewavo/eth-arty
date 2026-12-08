SIM = ghdl
TOPLEVEL_LANG = vhdl

VHDL_SOURCES = $(abspath ../../rtl/common/eth_crc32.vhd)

COCOTB_TOPLEVEL = eth_crc32
COCOTB_TEST_MODULES = test_eth_crc32

EXTRA_ARGS += --std=08
SIM_ARGS += --vcd=wave.vcd

include $(shell cocotb-config --makefiles)/Makefile.sim

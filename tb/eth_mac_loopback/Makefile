SIM = ghdl
TOPLEVEL_LANG = vhdl

VHDL_SOURCES = $(abspath ../../rtl/common/eth_crc32.vhd)
VHDL_SOURCES += $(abspath ../../rtl/mac/eth_mac_tx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/mac/eth_mac_rx.vhd)
VHDL_SOURCES += $(abspath eth_mac_loopback.vhd)

COCOTB_TOPLEVEL = eth_mac_loopback
COCOTB_TEST_MODULES = test_eth_mac_loopback

EXTRA_ARGS += --std=08
SIM_ARGS += --vcd=wave.vcd

include $(shell cocotb-config --makefiles)/Makefile.sim

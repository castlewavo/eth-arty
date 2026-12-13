SIM = ghdl
TOPLEVEL_LANG = vhdl

VHDL_SOURCES = $(abspath ../../rtl/common/eth_crc32.vhd)
VHDL_SOURCES += $(abspath ../../rtl/common/checksum_pkg.vhd)
VHDL_SOURCES += $(abspath ../../rtl/common/axis_async_frame_fifo.vhd)
VHDL_SOURCES += $(abspath ../../rtl/mac/eth_mac_rx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/mac/eth_mac_tx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/eth_axis_rx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/eth_axis_tx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/eth_axis_demux.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/eth_axis_arb_mux.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/arp_responder.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/ipv4_axis_rx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/ipv4_axis_tx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/icmp_echo_responder.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/ipv4_axis_demux.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/ipv4_axis_arb_mux.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/udp_axis_rx.vhd)
VHDL_SOURCES += $(abspath ../../rtl/network/udp_axis_tx.vhd)

VHDL_SOURCES += $(abspath ../../rtl/application/udp_echo.vhd)

VHDL_SOURCES += $(abspath ../../rtl/top/eth_network_core.vhd)
VHDL_SOURCES += $(abspath ../../rtl/top/udp_echo_core.vhd)

COCOTB_TOPLEVEL = udp_echo_core
COCOTB_TEST_MODULES = test_eth_network_core

GHDL_ARGS += --std=08
SIM_ARGS += --vcd=wave.vcd

include $(shell cocotb-config --makefiles)/Makefile.sim

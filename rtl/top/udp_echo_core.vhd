library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity udp_echo_core is
    generic (
        LOCAL_MAC : std_logic_vector(47 downto 0) := x"020000000001";
        LOCAL_IP : std_logic_vector(31 downto 0) := x"C0A80A02" --192.168.10.2
    );
    port (
        rx_clk    : in  std_logic;
        rx_rst    : in  std_logic;
        mii_rxd   : in  std_logic_vector(3 downto 0);
        mii_rx_dv : in  std_logic;
        mii_rx_er : in  std_logic;

        tx_clk    : in  std_logic;
        tx_rst    : in  std_logic;
        mii_txd   : out std_logic_vector(3 downto 0);
        mii_tx_en : out std_logic
    );
end entity;

architecture rtl of udp_echo_core is

    -- UDP RX to UDP echo
    signal echo_rx_src_mac   : std_logic_vector(47 downto 0);
    signal echo_rx_src_ip    : std_logic_vector(31 downto 0);
    signal echo_rx_dest_ip   : std_logic_vector(31 downto 0);
    signal echo_rx_src_port  : std_logic_vector(15 downto 0);
    signal echo_rx_dest_port : std_logic_vector(15 downto 0);
    signal echo_rx_length    : std_logic_vector(15 downto 0);
    signal echo_rx_hdr_valid : std_logic;
    signal echo_rx_hdr_ready : std_logic;

    signal echo_rx_data  : std_logic_vector(7 downto 0);
    signal echo_rx_valid : std_logic;
    signal echo_rx_ready : std_logic;
    signal echo_rx_last  : std_logic;
    signal echo_rx_user  : std_logic;

    -- UDP echo to UDP TX
    signal echo_tx_dest_mac  : std_logic_vector(47 downto 0);
    signal echo_tx_dest_ip   : std_logic_vector(31 downto 0);
    signal echo_tx_src_port  : std_logic_vector(15 downto 0);
    signal echo_tx_dest_port : std_logic_vector(15 downto 0);
    signal echo_tx_length    : std_logic_vector(15 downto 0);
    signal echo_tx_hdr_valid : std_logic;
    signal echo_tx_hdr_ready : std_logic;

    signal echo_tx_data  : std_logic_vector(7 downto 0);
    signal echo_tx_valid : std_logic;
    signal echo_tx_ready : std_logic;
    signal echo_tx_last  : std_logic;

begin

    network : entity work.eth_network_core
        generic map (LOCAL_MAC => LOCAL_MAC, LOCAL_IP => LOCAL_IP)
        port map (
            rx_clk => rx_clk,
            rx_rst => rx_rst,
            mii_rxd => mii_rxd,
            mii_rx_dv => mii_rx_dv,
            mii_rx_er => mii_rx_er,
            tx_clk => tx_clk,
            tx_rst => tx_rst,
            mii_txd => mii_txd,
            mii_tx_en => mii_tx_en,
            m_udp_hdr_src_mac       => echo_rx_src_mac,
            m_udp_hdr_src_ip        => echo_rx_src_ip,
            m_udp_hdr_dest_ip       => echo_rx_dest_ip,
            m_udp_hdr_src_port      => echo_rx_src_port,
            m_udp_hdr_dest_port     => echo_rx_dest_port,
            m_udp_hdr_length        => echo_rx_length,
            m_udp_hdr_valid         => echo_rx_hdr_valid,
            m_udp_hdr_ready         => echo_rx_hdr_ready,
            m_udp_axis_tdata        => echo_rx_data,
            m_udp_axis_tvalid       => echo_rx_valid,
            m_udp_axis_tready       => echo_rx_ready,
            m_udp_axis_tlast        => echo_rx_last,
            m_udp_axis_tuser        => echo_rx_user,
            s_udp_hdr_dest_mac      => echo_tx_dest_mac,
            s_udp_hdr_dest_ip       => echo_tx_dest_ip,
            s_udp_hdr_src_port      => echo_tx_src_port,
            s_udp_hdr_dest_port     => echo_tx_dest_port,
            s_udp_hdr_length        => echo_tx_length,
            s_udp_hdr_valid         => echo_tx_hdr_valid,
            s_udp_hdr_ready         => echo_tx_hdr_ready,
            s_udp_axis_tdata        => echo_tx_data,
            s_udp_axis_tvalid       => echo_tx_valid,
            s_udp_axis_tready       => echo_tx_ready,
            s_udp_axis_tlast        => echo_tx_last
        );

    udp_app : entity work.udp_echo
        generic map (
            LOCAL_PORT => x"1388"
        )
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_src_mac   => echo_rx_src_mac,
            s_hdr_src_ip    => echo_rx_src_ip,
            s_hdr_dest_ip   => echo_rx_dest_ip,
            s_hdr_src_port  => echo_rx_src_port,
            s_hdr_dest_port => echo_rx_dest_port,
            s_hdr_length    => echo_rx_length,
            s_hdr_valid     => echo_rx_hdr_valid,
            s_hdr_ready     => echo_rx_hdr_ready,

            s_axis_tdata  => echo_rx_data,
            s_axis_tvalid => echo_rx_valid,
            s_axis_tready => echo_rx_ready,
            s_axis_tlast  => echo_rx_last,
            s_axis_tuser  => echo_rx_user,

            m_hdr_dest_mac  => echo_tx_dest_mac,
            m_hdr_dest_ip   => echo_tx_dest_ip,
            m_hdr_src_port  => echo_tx_src_port,
            m_hdr_dest_port => echo_tx_dest_port,
            m_hdr_length    => echo_tx_length,
            m_hdr_valid     => echo_tx_hdr_valid,
            m_hdr_ready     => echo_tx_hdr_ready,

            m_axis_tdata  => echo_tx_data,
            m_axis_tvalid => echo_tx_valid,
            m_axis_tready => echo_tx_ready,
            m_axis_tlast  => echo_tx_last
        );

end architecture;

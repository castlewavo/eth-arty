library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_network_core is --just integration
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
        mii_tx_en : out std_logic;

        -- Application UDP interfaces (tx_clk domain)
        m_udp_hdr_src_mac       : out std_logic_vector(47 downto 0);
        m_udp_hdr_src_ip        : out std_logic_vector(31 downto 0);
        m_udp_hdr_dest_ip       : out std_logic_vector(31 downto 0);
        m_udp_hdr_src_port      : out std_logic_vector(15 downto 0);
        m_udp_hdr_dest_port     : out std_logic_vector(15 downto 0);
        m_udp_hdr_length        : out std_logic_vector(15 downto 0);
        m_udp_hdr_valid         : out std_logic;
        m_udp_hdr_ready         : in  std_logic;
        m_udp_axis_tdata        : out std_logic_vector(7 downto 0);
        m_udp_axis_tvalid       : out std_logic;
        m_udp_axis_tready       : in  std_logic;
        m_udp_axis_tlast        : out std_logic;
        m_udp_axis_tuser        : out std_logic;
        s_udp_hdr_dest_mac      : in  std_logic_vector(47 downto 0);
        s_udp_hdr_dest_ip       : in  std_logic_vector(31 downto 0);
        s_udp_hdr_src_port      : in  std_logic_vector(15 downto 0);
        s_udp_hdr_dest_port     : in  std_logic_vector(15 downto 0);
        s_udp_hdr_length        : in  std_logic_vector(15 downto 0);
        s_udp_hdr_valid         : in  std_logic;
        s_udp_hdr_ready         : out std_logic;
        s_udp_axis_tdata        : in  std_logic_vector(7 downto 0);
        s_udp_axis_tvalid       : in  std_logic;
        s_udp_axis_tready       : out std_logic;
        s_udp_axis_tlast        : in  std_logic
    );
end entity;

architecture rtl of eth_network_core is

    -- RX MAC to FIFO
    signal rx_data  : std_logic_vector(7 downto 0);
    signal rx_valid : std_logic;
    signal rx_ready : std_logic;
    signal rx_last  : std_logic;
    signal rx_user  : std_logic;

    -- FIFO to eth parser
    signal fifo_data  : std_logic_vector(7 downto 0);
    signal fifo_valid : std_logic;
    signal fifo_ready : std_logic;
    signal fifo_last  : std_logic;

    -- eth parser to ARP, header
    signal rx_hdr_dest_mac : std_logic_vector(47 downto 0);
    signal rx_hdr_src_mac  : std_logic_vector(47 downto 0);
    signal rx_hdr_eth_type : std_logic_vector(15 downto 0);
    signal rx_hdr_valid    : std_logic;
    signal rx_hdr_ready    : std_logic;

    -- eth parser to ARP, payload
    signal rx_payload_data  : std_logic_vector(7 downto 0);
    signal rx_payload_valid : std_logic;
    signal rx_payload_ready : std_logic;
    signal rx_payload_last  : std_logic;

    -- ARP to eth builder: header
    signal tx_hdr_dest_mac : std_logic_vector(47 downto 0);
    signal tx_hdr_src_mac  : std_logic_vector(47 downto 0);
    signal tx_hdr_eth_type : std_logic_vector(15 downto 0);
    signal tx_hdr_valid    : std_logic;
    signal tx_hdr_ready    : std_logic;

    -- ARP to eth builder: payload
    signal tx_payload_data  : std_logic_vector(7 downto 0);
    signal tx_payload_valid : std_logic;
    signal tx_payload_ready : std_logic;
    signal tx_payload_last  : std_logic;

    -- eth builder to TX MAC
    signal tx_data  : std_logic_vector(7 downto 0);
    signal tx_valid : std_logic;
    signal tx_ready : std_logic;
    signal tx_last  : std_logic;

        -- Demux to ARP
    signal arp_rx_dest_mac : std_logic_vector(47 downto 0);
    signal arp_rx_src_mac  : std_logic_vector(47 downto 0);
    signal arp_rx_eth_type : std_logic_vector(15 downto 0);
    signal arp_rx_hdr_valid : std_logic;
    signal arp_rx_hdr_ready : std_logic;

    signal arp_rx_data  : std_logic_vector(7 downto 0);
    signal arp_rx_valid : std_logic;
    signal arp_rx_ready : std_logic;
    signal arp_rx_last  : std_logic;

    -- ARP to arbiter
    signal arp_tx_dest_mac : std_logic_vector(47 downto 0);
    signal arp_tx_src_mac  : std_logic_vector(47 downto 0);
    signal arp_tx_eth_type : std_logic_vector(15 downto 0);
    signal arp_tx_hdr_valid : std_logic;
    signal arp_tx_hdr_ready : std_logic;

    signal arp_tx_data  : std_logic_vector(7 downto 0);
    signal arp_tx_valid : std_logic;
    signal arp_tx_ready : std_logic;
    signal arp_tx_last  : std_logic;

    -- Demux to IPv4 RX
    signal ip_rx_dest_mac : std_logic_vector(47 downto 0);
    signal ip_rx_src_mac  : std_logic_vector(47 downto 0);
    signal ip_rx_eth_type : std_logic_vector(15 downto 0);
    signal ip_rx_hdr_valid : std_logic;
    signal ip_rx_hdr_ready : std_logic;

    signal ip_rx_data  : std_logic_vector(7 downto 0);
    signal ip_rx_valid : std_logic;
    signal ip_rx_ready : std_logic;
    signal ip_rx_last  : std_logic;

    -- IPv4 RX to ICMP
    signal icmp_rx_src_mac  : std_logic_vector(47 downto 0);
    signal icmp_rx_src_ip   : std_logic_vector(31 downto 0);
    signal icmp_rx_dest_ip  : std_logic_vector(31 downto 0);
    signal icmp_rx_protocol : std_logic_vector(7 downto 0);
    signal icmp_rx_length   : std_logic_vector(15 downto 0);
    signal icmp_rx_hdr_valid : std_logic;
    signal icmp_rx_hdr_ready : std_logic;

    signal icmp_rx_data  : std_logic_vector(7 downto 0);
    signal icmp_rx_valid : std_logic;
    signal icmp_rx_ready : std_logic;
    signal icmp_rx_last  : std_logic;
    signal icmp_rx_user  : std_logic;

    -- ICMP to IPv4 TX
    signal icmp_tx_dest_mac : std_logic_vector(47 downto 0);
    signal icmp_tx_dest_ip  : std_logic_vector(31 downto 0);
    signal icmp_tx_protocol : std_logic_vector(7 downto 0);
    signal icmp_tx_length   : std_logic_vector(15 downto 0);
    signal icmp_tx_hdr_valid : std_logic;
    signal icmp_tx_hdr_ready : std_logic;

    signal icmp_tx_data  : std_logic_vector(7 downto 0);
    signal icmp_tx_valid : std_logic;
    signal icmp_tx_ready : std_logic;
    signal icmp_tx_last  : std_logic;

    -- IPv4 TX to arbiter
    signal ip_tx_dest_mac : std_logic_vector(47 downto 0);
    signal ip_tx_src_mac  : std_logic_vector(47 downto 0);
    signal ip_tx_eth_type : std_logic_vector(15 downto 0);
    signal ip_tx_hdr_valid : std_logic;
    signal ip_tx_hdr_ready : std_logic;

    signal ip_tx_data  : std_logic_vector(7 downto 0);
    signal ip_tx_valid : std_logic;
    signal ip_tx_ready : std_logic;
    signal ip_tx_last  : std_logic;

        -- IPv4 RX to IPv4 demux
    signal ipv4_rx_src_mac  : std_logic_vector(47 downto 0);
    signal ipv4_rx_src_ip   : std_logic_vector(31 downto 0);
    signal ipv4_rx_dest_ip  : std_logic_vector(31 downto 0);
    signal ipv4_rx_protocol : std_logic_vector(7 downto 0);
    signal ipv4_rx_length   : std_logic_vector(15 downto 0);
    signal ipv4_rx_hdr_valid : std_logic;
    signal ipv4_rx_hdr_ready : std_logic;

    signal ipv4_rx_data  : std_logic_vector(7 downto 0);
    signal ipv4_rx_valid : std_logic;
    signal ipv4_rx_ready : std_logic;
    signal ipv4_rx_last  : std_logic;
    signal ipv4_rx_user  : std_logic;

    -- IPv4 demux to UDP RX
    signal udp_rx_src_mac  : std_logic_vector(47 downto 0);
    signal udp_rx_src_ip   : std_logic_vector(31 downto 0);
    signal udp_rx_dest_ip  : std_logic_vector(31 downto 0);
    signal udp_rx_protocol : std_logic_vector(7 downto 0);
    signal udp_rx_length   : std_logic_vector(15 downto 0);
    signal udp_rx_hdr_valid : std_logic;
    signal udp_rx_hdr_ready : std_logic;

    signal udp_rx_data  : std_logic_vector(7 downto 0);
    signal udp_rx_valid : std_logic;
    signal udp_rx_ready : std_logic;
    signal udp_rx_last  : std_logic;
    signal udp_rx_user  : std_logic;

    -- UDP TX to IPv4 arbiter
    signal udp_tx_dest_mac : std_logic_vector(47 downto 0);
    signal udp_tx_dest_ip  : std_logic_vector(31 downto 0);
    signal udp_tx_protocol : std_logic_vector(7 downto 0);
    signal udp_tx_length   : std_logic_vector(15 downto 0);
    signal udp_tx_hdr_valid : std_logic;
    signal udp_tx_hdr_ready : std_logic;

    signal udp_tx_data  : std_logic_vector(7 downto 0);
    signal udp_tx_valid : std_logic;
    signal udp_tx_ready : std_logic;
    signal udp_tx_last  : std_logic;

    -- IPv4 arbiter to IPv4 TX
    signal ipv4_tx_dest_mac : std_logic_vector(47 downto 0);
    signal ipv4_tx_dest_ip  : std_logic_vector(31 downto 0);
    signal ipv4_tx_protocol : std_logic_vector(7 downto 0);
    signal ipv4_tx_length   : std_logic_vector(15 downto 0);
    signal ipv4_tx_hdr_valid : std_logic;
    signal ipv4_tx_hdr_ready : std_logic;

    signal ipv4_tx_data  : std_logic_vector(7 downto 0);
    signal ipv4_tx_valid : std_logic;
    signal ipv4_tx_ready : std_logic;
    signal ipv4_tx_last  : std_logic;

begin

    rx_mac : entity work.eth_mac_rx
        port map (
            clk           => rx_clk,
            rst           => rx_rst,
            mii_rxd       => mii_rxd,
            mii_rx_dv     => mii_rx_dv,
            mii_rx_er     => mii_rx_er,
            m_axis_tdata  => rx_data,
            m_axis_tvalid => rx_valid,
            m_axis_tready => rx_ready,
            m_axis_tlast  => rx_last,
            m_axis_tuser  => rx_user
        );

    frame_fifo : entity work.axis_async_frame_fifo
        generic map (
            DATA_WIDTH      => 8,
            SLOT_BITS       => 1,
            SLOT_ADDR_WIDTH => 11,
            MAX_FRAME_BYTES => 1514
        )
        port map (
            s_axis_clk    => rx_clk,
            s_axis_rst    => rx_rst,
            s_axis_tdata  => rx_data,
            s_axis_tvalid => rx_valid,
            s_axis_tready => rx_ready,
            s_axis_tlast  => rx_last,
            s_axis_tuser  => rx_user,
            s_axis_drop   => open,

            m_axis_clk    => tx_clk,
            m_axis_rst    => tx_rst,
            m_axis_tdata  => fifo_data,
            m_axis_tvalid => fifo_valid,
            m_axis_tready => fifo_ready,
            m_axis_tlast  => fifo_last,
            m_axis_tuser  => open
        );

    eth_rx : entity work.eth_axis_rx
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_axis_tdata  => fifo_data,
            s_axis_tvalid => fifo_valid,
            s_axis_tready => fifo_ready,
            s_axis_tlast  => fifo_last,

            m_hdr_dest_mac => rx_hdr_dest_mac,
            m_hdr_src_mac  => rx_hdr_src_mac,
            m_hdr_eth_type => rx_hdr_eth_type,
            m_hdr_valid    => rx_hdr_valid,
            m_hdr_ready    => rx_hdr_ready,

            m_axis_tdata  => rx_payload_data,
            m_axis_tvalid => rx_payload_valid,
            m_axis_tready => rx_payload_ready,
            m_axis_tlast  => rx_payload_last
        );

    eth_demux : entity work.eth_axis_demux
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac => rx_hdr_dest_mac,
            s_hdr_src_mac  => rx_hdr_src_mac,
            s_hdr_eth_type => rx_hdr_eth_type,
            s_hdr_valid    => rx_hdr_valid,
            s_hdr_ready    => rx_hdr_ready,

            s_axis_tdata  => rx_payload_data,
            s_axis_tvalid => rx_payload_valid,
            s_axis_tready => rx_payload_ready,
            s_axis_tlast  => rx_payload_last,

            arp_hdr_dest_mac => arp_rx_dest_mac,
            arp_hdr_src_mac  => arp_rx_src_mac,
            arp_hdr_eth_type => arp_rx_eth_type,
            arp_hdr_valid    => arp_rx_hdr_valid,
            arp_hdr_ready    => arp_rx_hdr_ready,

            arp_axis_tdata  => arp_rx_data,
            arp_axis_tvalid => arp_rx_valid,
            arp_axis_tready => arp_rx_ready,
            arp_axis_tlast  => arp_rx_last,

            ip_hdr_dest_mac => ip_rx_dest_mac,
            ip_hdr_src_mac  => ip_rx_src_mac,
            ip_hdr_eth_type => ip_rx_eth_type,
            ip_hdr_valid    => ip_rx_hdr_valid,
            ip_hdr_ready    => ip_rx_hdr_ready,

            ip_axis_tdata  => ip_rx_data,
            ip_axis_tvalid => ip_rx_valid,
            ip_axis_tready => ip_rx_ready,
            ip_axis_tlast  => ip_rx_last
        );

    arp : entity work.arp_responder
        generic map (
            LOCAL_MAC => LOCAL_MAC,
            LOCAL_IP  => LOCAL_IP
        )
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac => arp_rx_dest_mac,
            s_hdr_src_mac  => arp_rx_src_mac,
            s_hdr_eth_type => arp_rx_eth_type,
            s_hdr_valid    => arp_rx_hdr_valid,
            s_hdr_ready    => arp_rx_hdr_ready,

            s_axis_tdata  => arp_rx_data,
            s_axis_tvalid => arp_rx_valid,
            s_axis_tready => arp_rx_ready,
            s_axis_tlast  => arp_rx_last,

            m_hdr_dest_mac => arp_tx_dest_mac,
            m_hdr_src_mac  => arp_tx_src_mac,
            m_hdr_eth_type => arp_tx_eth_type,
            m_hdr_valid    => arp_tx_hdr_valid,
            m_hdr_ready    => arp_tx_hdr_ready,

            m_axis_tdata  => arp_tx_data,
            m_axis_tvalid => arp_tx_valid,
            m_axis_tready => arp_tx_ready,
            m_axis_tlast  => arp_tx_last
        );

    ip_rx : entity work.ipv4_axis_rx
        generic map (
            LOCAL_IP => LOCAL_IP
        )
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac => ip_rx_dest_mac,
            s_hdr_src_mac  => ip_rx_src_mac,
            s_hdr_eth_type => ip_rx_eth_type,
            s_hdr_valid    => ip_rx_hdr_valid,
            s_hdr_ready    => ip_rx_hdr_ready,

            s_axis_tdata  => ip_rx_data,
            s_axis_tvalid => ip_rx_valid,
            s_axis_tready => ip_rx_ready,
            s_axis_tlast  => ip_rx_last,

            m_hdr_src_mac  => ipv4_rx_src_mac,
            m_hdr_src_ip   => ipv4_rx_src_ip,
            m_hdr_dest_ip  => ipv4_rx_dest_ip,
            m_hdr_protocol => ipv4_rx_protocol,
            m_hdr_length   => ipv4_rx_length,
            m_hdr_valid    => ipv4_rx_hdr_valid,
            m_hdr_ready    => ipv4_rx_hdr_ready,

            m_axis_tdata  => ipv4_rx_data,
            m_axis_tvalid => ipv4_rx_valid,
            m_axis_tready => ipv4_rx_ready,
            m_axis_tlast  => ipv4_rx_last,
            m_axis_tuser  => ipv4_rx_user
        );

    icmp : entity work.icmp_echo_responder
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_src_mac  => icmp_rx_src_mac,
            s_hdr_src_ip   => icmp_rx_src_ip,
            s_hdr_dest_ip  => icmp_rx_dest_ip,
            s_hdr_protocol => icmp_rx_protocol,
            s_hdr_length   => icmp_rx_length,
            s_hdr_valid    => icmp_rx_hdr_valid,
            s_hdr_ready    => icmp_rx_hdr_ready,

            s_axis_tdata  => icmp_rx_data,
            s_axis_tvalid => icmp_rx_valid,
            s_axis_tready => icmp_rx_ready,
            s_axis_tlast  => icmp_rx_last,
            s_axis_tuser  => icmp_rx_user,

            m_hdr_dest_mac => icmp_tx_dest_mac,
            m_hdr_dest_ip  => icmp_tx_dest_ip,
            m_hdr_protocol => icmp_tx_protocol,
            m_hdr_length   => icmp_tx_length,
            m_hdr_valid    => icmp_tx_hdr_valid,
            m_hdr_ready    => icmp_tx_hdr_ready,

            m_axis_tdata  => icmp_tx_data,
            m_axis_tvalid => icmp_tx_valid,
            m_axis_tready => icmp_tx_ready,
            m_axis_tlast  => icmp_tx_last
        );

    ip_tx : entity work.ipv4_axis_tx
        generic map (
            LOCAL_MAC => LOCAL_MAC,
            LOCAL_IP  => LOCAL_IP
        )
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac => ipv4_tx_dest_mac,
            s_hdr_dest_ip  => ipv4_tx_dest_ip,
            s_hdr_protocol => ipv4_tx_protocol,
            s_hdr_length   => ipv4_tx_length,
            s_hdr_valid    => ipv4_tx_hdr_valid,
            s_hdr_ready    => ipv4_tx_hdr_ready,

            s_axis_tdata  => ipv4_tx_data,
            s_axis_tvalid => ipv4_tx_valid,
            s_axis_tready => ipv4_tx_ready,
            s_axis_tlast  => ipv4_tx_last,

            m_hdr_dest_mac => ip_tx_dest_mac,
            m_hdr_src_mac  => ip_tx_src_mac,
            m_hdr_eth_type => ip_tx_eth_type,
            m_hdr_valid    => ip_tx_hdr_valid,
            m_hdr_ready    => ip_tx_hdr_ready,

            m_axis_tdata  => ip_tx_data,
            m_axis_tvalid => ip_tx_valid,
            m_axis_tready => ip_tx_ready,
            m_axis_tlast  => ip_tx_last
        );

    ip_arb : entity work.ipv4_axis_arb_mux
        port map (
            clk => tx_clk,
            rst => tx_rst,

            icmp_hdr_dest_mac => icmp_tx_dest_mac,
            icmp_hdr_dest_ip  => icmp_tx_dest_ip,
            icmp_hdr_protocol => icmp_tx_protocol,
            icmp_hdr_length   => icmp_tx_length,
            icmp_hdr_valid    => icmp_tx_hdr_valid,
            icmp_hdr_ready    => icmp_tx_hdr_ready,

            icmp_axis_tdata  => icmp_tx_data,
            icmp_axis_tvalid => icmp_tx_valid,
            icmp_axis_tready => icmp_tx_ready,
            icmp_axis_tlast  => icmp_tx_last,

            udp_hdr_dest_mac => udp_tx_dest_mac,
            udp_hdr_dest_ip  => udp_tx_dest_ip,
            udp_hdr_protocol => udp_tx_protocol,
            udp_hdr_length   => udp_tx_length,
            udp_hdr_valid    => udp_tx_hdr_valid,
            udp_hdr_ready    => udp_tx_hdr_ready,

            udp_axis_tdata  => udp_tx_data,
            udp_axis_tvalid => udp_tx_valid,
            udp_axis_tready => udp_tx_ready,
            udp_axis_tlast  => udp_tx_last,

            m_hdr_dest_mac => ipv4_tx_dest_mac,
            m_hdr_dest_ip  => ipv4_tx_dest_ip,
            m_hdr_protocol => ipv4_tx_protocol,
            m_hdr_length   => ipv4_tx_length,
            m_hdr_valid    => ipv4_tx_hdr_valid,
            m_hdr_ready    => ipv4_tx_hdr_ready,

            m_axis_tdata  => ipv4_tx_data,
            m_axis_tvalid => ipv4_tx_valid,
            m_axis_tready => ipv4_tx_ready,
            m_axis_tlast  => ipv4_tx_last
        );

    ip_demux : entity work.ipv4_axis_demux
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_src_mac  => ipv4_rx_src_mac,
            s_hdr_src_ip   => ipv4_rx_src_ip,
            s_hdr_dest_ip  => ipv4_rx_dest_ip,
            s_hdr_protocol => ipv4_rx_protocol,
            s_hdr_length   => ipv4_rx_length,
            s_hdr_valid    => ipv4_rx_hdr_valid,
            s_hdr_ready    => ipv4_rx_hdr_ready,

            s_axis_tdata  => ipv4_rx_data,
            s_axis_tvalid => ipv4_rx_valid,
            s_axis_tready => ipv4_rx_ready,
            s_axis_tlast  => ipv4_rx_last,
            s_axis_tuser  => ipv4_rx_user,

            icmp_hdr_src_mac  => icmp_rx_src_mac,
            icmp_hdr_src_ip   => icmp_rx_src_ip,
            icmp_hdr_dest_ip  => icmp_rx_dest_ip,
            icmp_hdr_protocol => icmp_rx_protocol,
            icmp_hdr_length   => icmp_rx_length,
            icmp_hdr_valid    => icmp_rx_hdr_valid,
            icmp_hdr_ready    => icmp_rx_hdr_ready,

            icmp_axis_tdata  => icmp_rx_data,
            icmp_axis_tvalid => icmp_rx_valid,
            icmp_axis_tready => icmp_rx_ready,
            icmp_axis_tlast  => icmp_rx_last,
            icmp_axis_tuser  => icmp_rx_user,

            udp_hdr_src_mac  => udp_rx_src_mac,
            udp_hdr_src_ip   => udp_rx_src_ip,
            udp_hdr_dest_ip  => udp_rx_dest_ip,
            udp_hdr_protocol => udp_rx_protocol,
            udp_hdr_length   => udp_rx_length,
            udp_hdr_valid    => udp_rx_hdr_valid,
            udp_hdr_ready    => udp_rx_hdr_ready,

            udp_axis_tdata  => udp_rx_data,
            udp_axis_tvalid => udp_rx_valid,
            udp_axis_tready => udp_rx_ready,
            udp_axis_tlast  => udp_rx_last,
            udp_axis_tuser  => udp_rx_user
        );

    udp_rx : entity work.udp_axis_rx
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_src_mac  => udp_rx_src_mac,
            s_hdr_src_ip   => udp_rx_src_ip,
            s_hdr_dest_ip  => udp_rx_dest_ip,
            s_hdr_protocol => udp_rx_protocol,
            s_hdr_length   => udp_rx_length,
            s_hdr_valid    => udp_rx_hdr_valid,
            s_hdr_ready    => udp_rx_hdr_ready,

            s_axis_tdata  => udp_rx_data,
            s_axis_tvalid => udp_rx_valid,
            s_axis_tready => udp_rx_ready,
            s_axis_tlast  => udp_rx_last,
            s_axis_tuser  => udp_rx_user,

            m_hdr_src_mac   => m_udp_hdr_src_mac,
            m_hdr_src_ip    => m_udp_hdr_src_ip,
            m_hdr_dest_ip   => m_udp_hdr_dest_ip,
            m_hdr_src_port  => m_udp_hdr_src_port,
            m_hdr_dest_port => m_udp_hdr_dest_port,
            m_hdr_length    => m_udp_hdr_length,
            m_hdr_valid     => m_udp_hdr_valid,
            m_hdr_ready     => m_udp_hdr_ready,

            m_axis_tdata  => m_udp_axis_tdata,
            m_axis_tvalid => m_udp_axis_tvalid,
            m_axis_tready => m_udp_axis_tready,
            m_axis_tlast  => m_udp_axis_tlast,
            m_axis_tuser  => m_udp_axis_tuser
        );

    udp_tx : entity work.udp_axis_tx
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac  => s_udp_hdr_dest_mac,
            s_hdr_dest_ip   => s_udp_hdr_dest_ip,
            s_hdr_src_port  => s_udp_hdr_src_port,
            s_hdr_dest_port => s_udp_hdr_dest_port,
            s_hdr_length    => s_udp_hdr_length,
            s_hdr_valid     => s_udp_hdr_valid,
            s_hdr_ready     => s_udp_hdr_ready,

            s_axis_tdata  => s_udp_axis_tdata,
            s_axis_tvalid => s_udp_axis_tvalid,
            s_axis_tready => s_udp_axis_tready,
            s_axis_tlast  => s_udp_axis_tlast,

            m_hdr_dest_mac => udp_tx_dest_mac,
            m_hdr_dest_ip  => udp_tx_dest_ip,
            m_hdr_protocol => udp_tx_protocol,
            m_hdr_length   => udp_tx_length,
            m_hdr_valid    => udp_tx_hdr_valid,
            m_hdr_ready    => udp_tx_hdr_ready,

            m_axis_tdata  => udp_tx_data,
            m_axis_tvalid => udp_tx_valid,
            m_axis_tready => udp_tx_ready,
            m_axis_tlast  => udp_tx_last
        );

    eth_arb : entity work.eth_axis_arb_mux
        port map (
            clk => tx_clk,
            rst => tx_rst,

            arp_hdr_dest_mac => arp_tx_dest_mac,
            arp_hdr_src_mac  => arp_tx_src_mac,
            arp_hdr_eth_type => arp_tx_eth_type,
            arp_hdr_valid    => arp_tx_hdr_valid,
            arp_hdr_ready    => arp_tx_hdr_ready,

            arp_axis_tdata  => arp_tx_data,
            arp_axis_tvalid => arp_tx_valid,
            arp_axis_tready => arp_tx_ready,
            arp_axis_tlast  => arp_tx_last,

            ip_hdr_dest_mac => ip_tx_dest_mac,
            ip_hdr_src_mac  => ip_tx_src_mac,
            ip_hdr_eth_type => ip_tx_eth_type,
            ip_hdr_valid    => ip_tx_hdr_valid,
            ip_hdr_ready    => ip_tx_hdr_ready,

            ip_axis_tdata  => ip_tx_data,
            ip_axis_tvalid => ip_tx_valid,
            ip_axis_tready => ip_tx_ready,
            ip_axis_tlast  => ip_tx_last,

            m_hdr_dest_mac => tx_hdr_dest_mac,
            m_hdr_src_mac  => tx_hdr_src_mac,
            m_hdr_eth_type => tx_hdr_eth_type,
            m_hdr_valid    => tx_hdr_valid,
            m_hdr_ready    => tx_hdr_ready,

            m_axis_tdata  => tx_payload_data,
            m_axis_tvalid => tx_payload_valid,
            m_axis_tready => tx_payload_ready,
            m_axis_tlast  => tx_payload_last
        );

    eth_tx : entity work.eth_axis_tx
        port map (
            clk => tx_clk,
            rst => tx_rst,

            s_hdr_dest_mac => tx_hdr_dest_mac,
            s_hdr_src_mac  => tx_hdr_src_mac,
            s_hdr_eth_type => tx_hdr_eth_type,
            s_hdr_valid    => tx_hdr_valid,
            s_hdr_ready    => tx_hdr_ready,

            s_axis_tdata  => tx_payload_data,
            s_axis_tvalid => tx_payload_valid,
            s_axis_tready => tx_payload_ready,
            s_axis_tlast  => tx_payload_last,

            m_axis_tdata  => tx_data,
            m_axis_tvalid => tx_valid,
            m_axis_tready => tx_ready,
            m_axis_tlast  => tx_last
        );

    tx_mac : entity work.eth_mac_tx
        port map (
            clk           => tx_clk,
            rst           => tx_rst,
            s_axis_tdata  => tx_data,
            s_axis_tvalid => tx_valid,
            s_axis_tready => tx_ready,
            s_axis_tlast  => tx_last,
            mii_txd       => mii_txd,
            mii_tx_en     => mii_tx_en
        );

end architecture;

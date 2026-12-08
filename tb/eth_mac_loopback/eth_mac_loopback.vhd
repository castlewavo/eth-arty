library ieee;
use ieee.std_logic_1164.all;

entity eth_mac_loopback is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;

        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic;
        m_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of eth_mac_loopback is

    signal mii_data : std_logic_vector(3 downto 0);
    signal mii_en   : std_logic;

begin

    tx_mac : entity work.eth_mac_tx
        port map (
            clk           => clk,
            rst           => rst,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tvalid => s_axis_tvalid,
            s_axis_tready => s_axis_tready,
            s_axis_tlast  => s_axis_tlast,
            mii_txd       => mii_data,
            mii_tx_en     => mii_en
        );

    rx_mac : entity work.eth_mac_rx
        port map (
            clk           => clk,
            rst           => rst,
            mii_rxd       => mii_data,
            mii_rx_dv     => mii_en,
            mii_rx_er     => '0',
            m_axis_tdata  => m_axis_tdata,
            m_axis_tvalid => m_axis_tvalid,
            m_axis_tready => m_axis_tready,
            m_axis_tlast  => m_axis_tlast,
            m_axis_tuser  => m_axis_tuser
        );

end architecture;

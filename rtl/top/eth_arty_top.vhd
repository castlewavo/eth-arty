library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity eth_arty_top is
    port (
        CLK100MHZ   : in  std_logic;

        -- phy clk and reset
        eth_ref_clk : out std_logic;
        eth_rstn    : out std_logic;

        -- mii receive interface
        eth_rx_clk : in std_logic;
        eth_rxd    : in std_logic_vector(3 downto 0);
        eth_rx_dv  : in std_logic;
        eth_rxerr  : in std_logic;

        -- mii transmit interface
        eth_tx_clk  : in  std_logic;
        eth_txd     : out std_logic_vector(3 downto 0);
        eth_tx_en   : out std_logic
    );
end entity;

architecture rtl of eth_arty_top is

    component clk_wiz_0
        port (
            clk_in1  : in  std_logic;
            clk_out1 : out std_logic;
            locked   : out std_logic
        );
    end component;

    signal clk25       : std_logic;
    signal clk_locked  : std_logic;

    signal phy_rstn    : std_logic := '0';
    signal reset_count : natural range 0 to 25000 := 0;

    signal lock_sync   : std_logic_vector(1 downto 0) := "00";

    signal tx_rst_sync : std_logic_vector(1 downto 0) := "11";
    signal tx_rst      : std_logic := '1';

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of lock_sync   : signal is "TRUE";
    attribute ASYNC_REG of tx_rst_sync : signal is "TRUE";

    --signal axis_tdata  : std_logic_vector(7 downto 0);
    --signal axis_tvalid : std_logic;
    --signal axis_tready : std_logic;
    --signal axis_tlast  : std_logic;
      
    signal rx_rst_sync : std_logic_vector(1 downto 0) := "11";
    signal rx_rst      : std_logic := '1';
    
    attribute ASYNC_REG of rx_rst_sync : signal is "TRUE";
    
    signal rx_tdata    : std_logic_vector(7 downto 0);
    signal rx_tvalid   : std_logic;
    signal rx_tlast    : std_logic;
    signal rx_tuser    : std_logic;
    
    --attribute MARK_DEBUG : string;
    
    --attribute MARK_DEBUG of rx_tdata  : signal is "TRUE";
    --attribute MARK_DEBUG of rx_tvalid : signal is "TRUE";
    --attribute MARK_DEBUG of rx_tlast  : signal is "TRUE";
    --attribute MARK_DEBUG of rx_tuser  : signal is "TRUE";

begin

    clock_gen : clk_wiz_0
        port map (
            clk_in1  => CLK100MHZ,
            clk_out1 => clk25,
            locked   => clk_locked
        );

    ref_clk_oddr : ODDR
        generic map (
            DDR_CLK_EDGE => "SAME_EDGE"
        )
        port map (
            Q  => eth_ref_clk,
            C  => clk25,
            CE => '1',
            D1 => '1',
            D2 => '0',
            R  => '0',
            S  => '0'
        );

    process(clk25, clk_locked)
    begin
        if clk_locked = '0' then
            lock_sync <= "00";
        elsif rising_edge(clk25) then
            lock_sync <= lock_sync(0) & '1';
        end if;
    end process;

    -- hold phy in reset for 1 ms after mmcm lock
    process(clk25, lock_sync(1))
    begin
        if lock_sync(1) = '0' then
            reset_count <= 0;
            phy_rstn <= '0';
        elsif rising_edge(clk25) then
            if reset_count < 25000 then
                reset_count <= reset_count + 1;
                phy_rstn <= '0';
            else
                phy_rstn <= '1';
            end if;
        end if;
    end process;

    eth_rstn <= phy_rstn;

    -- Reset synch, tx clock domain
    process(eth_tx_clk, phy_rstn)
    begin
        if phy_rstn = '0' then
            tx_rst_sync <= "11";
        elsif rising_edge(eth_tx_clk) then
            tx_rst_sync <= tx_rst_sync(0) & '0';
            tx_rst <= tx_rst_sync(1);
        end if;
    end process;

    -- Reset synch, rx clock domain
    process(eth_rx_clk, phy_rstn)
        begin
            if phy_rstn = '0' then
                rx_rst_sync <= "11";
            elsif rising_edge(eth_rx_clk) then
                rx_rst_sync <= rx_rst_sync(0) & '0';
                rx_rst <= rx_rst_sync(1);
            end if;
        end process;
        
    --app : entity work.eth_echo_core
--    port map (
--        rx_clk    => eth_rx_clk,
--        rx_rst    => rx_rst,
--        mii_rxd   => eth_rxd,
--        mii_rx_dv => eth_rx_dv,
--        mii_rx_er => eth_rxerr,

--        tx_clk    => eth_tx_clk,
--        tx_rst    => tx_rst,
--        mii_txd   => eth_txd,
--        mii_tx_en => eth_tx_en
--    );

    app : entity work.udp_echo_core
    port map (
        rx_clk    => eth_rx_clk,
        rx_rst    => rx_rst,
        mii_rxd   => eth_rxd,
        mii_rx_dv => eth_rx_dv,
        mii_rx_er => eth_rxerr,

        tx_clk    => eth_tx_clk,
        tx_rst    => tx_rst,
        mii_txd   => eth_txd,
        mii_tx_en => eth_tx_en
    );    

        

end architecture;


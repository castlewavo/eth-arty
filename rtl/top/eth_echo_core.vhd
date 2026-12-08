library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_echo_core is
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

architecture rtl of eth_echo_core is

    -- RX MAC to FIFO
    signal rx_data  : std_logic_vector(7 downto 0);
    signal rx_valid : std_logic;
    signal rx_ready : std_logic;
    signal rx_last  : std_logic;
    signal rx_user  : std_logic;

    -- FIFO to echo logic
    signal fifo_data  : std_logic_vector(7 downto 0);
    signal fifo_valid : std_logic;
    signal fifo_ready : std_logic;
    signal fifo_last  : std_logic;

    -- Echo logic to TX MAC
    signal tx_data  : std_logic_vector(7 downto 0);
    signal tx_valid : std_logic;
    signal tx_ready : std_logic;
    signal tx_last  : std_logic;

    type state_t is (READ_HEADER, SEND_HEADER, SEND_PAYLOAD, DROP_FRAME);
    signal state : state_t := READ_HEADER;

    type header_t is array (0 to 13) of std_logic_vector(7 downto 0);
    signal header : header_t;
    signal idx : natural range 0 to 13;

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

    echo_state_achine: process(tx_clk)
    begin
        if rising_edge(tx_clk) then
            if tx_rst = '1' then
                state <= READ_HEADER;
                idx   <= 0;
            else
                case state is
                    when READ_HEADER =>
                        if fifo_valid = '1' then
                            header(idx) <= fifo_data;
                            if fifo_last = '1' then
                                -- Frame ended too early
                                idx <= 0;
                            elsif idx = 13 then
                                idx <= 0;
                                --Destination: 02:00:00:00:00:01
                                --EtherType: 0x88B5
                                if header(0) = x"02" and header(1) = x"00" and header(2) = x"00" and header(3) = x"00" and header(4) = x"00" and header(5) = x"01" and header(12) = x"88" and fifo_data = x"B5" then
                                    state <= SEND_HEADER;
                                else
                                    state <= DROP_FRAME;
                                end if;
                            else
                                idx <= idx + 1;
                            end if;
                        end if;
                    when SEND_HEADER =>
                        if tx_ready = '1' then
                            if idx = 13 then
                                idx <= 0;
                                state <= SEND_PAYLOAD;
                            else
                                idx <= idx + 1;
                            end if;
                        end if;
                    when SEND_PAYLOAD =>
                        if fifo_valid = '1' and tx_ready = '1' and fifo_last = '1' then
                            state <= READ_HEADER;
                            idx <= 0;
                        end if;
                    when DROP_FRAME =>
                        if fifo_valid = '1' and fifo_last = '1' then
                            state <= READ_HEADER;
                            idx <= 0;
                        end if;
                end case;
            end if;
        end if;
    end process;

    echo_output_logic: process(all)
    begin
        fifo_ready <= '0';
        tx_data  <= (others => '0');
        tx_valid <= '0';
        tx_last  <= '0';
        case state is
            when READ_HEADER =>
                fifo_ready <= '1';
            when SEND_HEADER =>
                tx_valid <= '1';
                if idx < 6 then
                    -- source becomes destination
                    tx_data <= header(idx + 6);
                elsif idx < 12 then
                    -- destination becomes source
                    tx_data <= header(idx - 6);
                else
                    -- preserve EtherType
                    tx_data <= header(idx);
                end if;
            when SEND_PAYLOAD =>
                tx_data  <= fifo_data;
                tx_valid <= fifo_valid;
                tx_last  <= fifo_last;
                fifo_ready <= tx_ready;
            when DROP_FRAME =>
                fifo_ready <= '1';
        end case;
    end process;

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


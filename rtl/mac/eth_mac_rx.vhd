library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_mac_rx is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;

        -- MII input
        mii_rxd       : in  std_logic_vector(3 downto 0);
        mii_rx_dv     : in  std_logic;
        mii_rx_er     : in  std_logic;

        -- AXI-Stream output
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic;
        m_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of eth_mac_rx is

    type state_t is (IDLE, PREAMBLE, DATA, FINISH, DROP);
    signal state : state_t := IDLE;

    signal nibble_sel     : std_logic;
    signal low_nibble     : std_logic_vector(3 downto 0);

    signal assembled_byte : std_logic_vector(7 downto 0);
    signal byte_valid     : std_logic;

    signal delay_buffer   : std_logic_vector(39 downto 0);

    signal pre_count      : natural range 0 to 15;
    signal byte_count     : natural range 0 to 1519;

    signal frame_error    : std_logic;

    signal crc_init       : std_logic;
    signal crc_valid      : std_logic;
    signal crc_data       : std_logic_vector(7 downto 0);
    signal crc_out        : std_logic_vector(31 downto 0);

    constant CRC_RESIDUE : std_logic_vector(31 downto 0) := x"2144DF1C";

    component eth_crc32
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        crc_init   : in  std_logic;
        data_valid : in  std_logic;
        data_in    : in  std_logic_vector(7 downto 0);
        crc_out    : out std_logic_vector(31 downto 0)
    );
	end component;

begin

    crc : eth_crc32 port map (
            clk        => clk,
            rst        => rst,
            crc_init   => crc_init,
            data_valid => crc_valid,
            data_in    => crc_data,
            crc_out    => crc_out
        );

    assembled_byte <= mii_rxd & low_nibble;
    byte_valid <= '1' when state = DATA and mii_rx_dv = '1' and nibble_sel = '1' else '0';

    crc_init <= '1' when state = PREAMBLE and pre_count = 15 else '0';
    crc_valid <= byte_valid;
    crc_data  <= assembled_byte;

    state_machine : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state        <= IDLE;
                pre_count    <= 0;
                byte_count   <= 0;
                nibble_sel   <= '0';
                low_nibble   <= (others => '0');
                delay_buffer <= (others => '0');
                frame_error  <= '0';
            else
                case state is
                    when IDLE =>
                        pre_count   <= 0;
                        byte_count  <= 0;
                        nibble_sel  <= '0';
                        frame_error <= '0';
                        if mii_rx_dv = '1' then
                            if mii_rxd = x"5" and
                               mii_rx_er = '0' then
                                pre_count <= 1;
                                state <= PREAMBLE;
                            else
                                state <= DROP;
                            end if;
                        end if;
                    when PREAMBLE =>
                        if mii_rx_dv = '0' then
                            state <= IDLE;
                        elsif mii_rx_er = '1' then
                            state <= DROP;
                        elsif pre_count = 15 then
                            if mii_rxd = x"D" then
                                state <= DATA;
                                nibble_sel <= '0';
                            else
                                state <= DROP;
                            end if;
                        elsif mii_rxd = x"5" then
                            pre_count <= pre_count + 1;
                        else
                            state <= DROP;
                        end if;
                    when DATA =>
                        if mii_rx_dv = '1' then
                            if mii_rx_er = '1' then
                                frame_error <= '1';
                            end if;
                            nibble_sel <= not nibble_sel;
                            if nibble_sel = '0' then
                                low_nibble <= mii_rxd;
                            else
                                -- Complete byte received
                                delay_buffer <= delay_buffer(31 downto 0) & assembled_byte;
                                if byte_count < 1519 then
                                    byte_count <= byte_count + 1;
                                end if;
                            end if;
                        else
                            -- Reception has ended
                            if nibble_sel = '1' then
                                frame_error <= '1';
                            end if;
                            state <= FINISH;
                        end if;
                    when FINISH =>
                        state <= IDLE;
                    when DROP =>
                        -- Ignore malformed preamble until reception ends
                        if mii_rx_dv = '0' then
                            state <= IDLE;
                        end if;

                end case;
            end if;
        end if;
    end process;

    output_logic : process(all) --logic for module output signals (axis)
    begin
        m_axis_tdata  <= delay_buffer(39 downto 32);
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';
        m_axis_tuser  <= '0';
        case state is
            when DATA =>
                if byte_valid = '1' and byte_count >= 5 then -- A new byte pushes out the oldest byte
                    m_axis_tvalid <= '1';
                end if;
            when FINISH =>
                -- Output final non-FCS byte
                if byte_count >= 5 then
                    m_axis_tvalid <= '1';
                    m_axis_tlast  <= '1';
                    if crc_out /= CRC_RESIDUE or frame_error = '1' or byte_count < 64 or byte_count > 1518 then
					   m_axis_tuser <= '1';
                    end if;
                end if;
            when others =>
                null;
        end case;
    end process;
end architecture;

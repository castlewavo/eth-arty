library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_frame_generator is
    generic (
        INTERVAL_CYCLES : positive := 25_000_000
    );
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;

        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of eth_frame_generator is

    type frame_t is array (natural range <>) of std_logic_vector(7 downto 0);
    constant FRAME : frame_t := (
        -- Dest MAC
        x"FF", x"FF", x"FF",
        x"FF", x"FF", x"FF",
        -- Src MAC
        x"02", x"00", x"00",
        x"00", x"00", x"01",
        -- EtherType
        x"88", x"B5",
        -- HELLO
        x"48", x"45", x"4C",
        x"4C", x"4F"
    );

    type state_t is (WAIT_INTERVAL, SEND);
    signal state : state_t := WAIT_INTERVAL;

    signal timer : natural range 0 to INTERVAL_CYCLES-1;
    signal idx   : natural range 0 to FRAME'length-1;

begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= WAIT_INTERVAL;
                timer <= 0;
                idx   <= 0;
            else
                case state is
                    when WAIT_INTERVAL =>
                        if timer = INTERVAL_CYCLES-1 then
                            timer <= 0;
                            idx   <= 0;
                            state <= SEND;
                        else
                            timer <= timer + 1;
                        end if;
                    when SEND =>
                        if m_axis_tready = '1' then
                            if idx = FRAME'length-1 then
                                state <= WAIT_INTERVAL;
                                idx   <= 0;
                            else
                                idx <= idx + 1;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;

    m_axis_tdata  <= FRAME(idx);
    m_axis_tvalid <= '1' when state = SEND else '0';
    m_axis_tlast  <= '1' when state = SEND and idx = FRAME'length-1 else '0';

end architecture;


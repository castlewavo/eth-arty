library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_axis_tx is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- eth header
        s_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        s_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        s_hdr_eth_type : in  std_logic_vector(15 downto 0);
        s_hdr_valid    : in  std_logic;
        s_hdr_ready    : out std_logic;

        -- eth payload
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Output eth frame
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of eth_axis_tx is

    type state_t is (IDLE, SEND_HEADER, SEND_PAYLOAD);
    signal state : state_t := IDLE;

    signal byte_count : natural range 0 to 13 := 0;
    signal header_reg : std_logic_vector(111 downto 0);
begin

    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state      <= IDLE;
                byte_count <= 0;
                header_reg <= (others => '0');
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            header_reg <= s_hdr_dest_mac & s_hdr_src_mac & s_hdr_eth_type;
                            byte_count <= 0;
                            state <= SEND_HEADER;
                        end if;
                    when SEND_HEADER =>
                        if m_axis_tvalid = '1' and m_axis_tready = '1' then
                            header_reg <= header_reg(103 downto 0) & x"00";
                            if byte_count = 13 then
                                byte_count <= 0;
                                state <= SEND_PAYLOAD;
                            else
                                byte_count <= byte_count + 1;
                            end if;
                        end if;
                    when SEND_PAYLOAD =>
                        if s_axis_tvalid = '1' and m_axis_tready = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
    begin
        s_hdr_ready <= '0';
        s_axis_tready <= '0';
        m_axis_tdata  <= (others => '0');
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';
        case state is
            when IDLE =>
                s_hdr_ready <= '1';
            when SEND_HEADER =>
                m_axis_tdata <= header_reg(111 downto 104);
                m_axis_tvalid <= '1';
            when SEND_PAYLOAD =>
                m_axis_tdata  <= s_axis_tdata;
                m_axis_tvalid <= s_axis_tvalid;
                m_axis_tlast  <= s_axis_tlast;
                s_axis_tready <= m_axis_tready;
        end case;
    end process;

end architecture;

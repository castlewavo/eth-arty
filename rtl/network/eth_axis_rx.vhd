library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_axis_rx is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- Input eth frame
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Decoded eth header
        m_hdr_dest_mac : out std_logic_vector(47 downto 0);
        m_hdr_src_mac  : out std_logic_vector(47 downto 0);
        m_hdr_eth_type : out std_logic_vector(15 downto 0);
        m_hdr_valid    : out std_logic;
        m_hdr_ready    : in  std_logic;

        -- eth payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of eth_axis_rx is

    type state_t is (READ_HEADER, SEND_HEADER, SEND_PAYLOAD);
    signal state : state_t := READ_HEADER;

    signal byte_count : natural range 0 to 13 := 0;
    signal dest_mac : std_logic_vector(47 downto 0);
    signal src_mac  : std_logic_vector(47 downto 0);
    signal eth_type : std_logic_vector(15 downto 0);

begin

    m_hdr_dest_mac <= dest_mac;
    m_hdr_src_mac  <= src_mac;
    m_hdr_eth_type <= eth_type;

    state_machine : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state      <= READ_HEADER;
                byte_count <= 0;
                dest_mac <= (others => '0');
                src_mac  <= (others => '0');
                eth_type <= (others => '0');
            else
                case state is
                    when READ_HEADER =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            case byte_count is
                                when 0 to 5 =>
                                    dest_mac <= dest_mac(39 downto 0) & s_axis_tdata;
                                when 6 to 11 =>
                                    src_mac <= src_mac(39 downto 0) & s_axis_tdata;
                                when 12 =>
                                    eth_type(15 downto 8) <= s_axis_tdata;
                                when 13 =>
                                    eth_type(7 downto 0) <= s_axis_tdata;
                            end case;
                            if s_axis_tlast = '1' then
                                -- Discard truncated/payload-free frames
                                byte_count <= 0;
                            elsif byte_count = 13 then
                                byte_count <= 0;
                                state <= SEND_HEADER;
                            else
                                byte_count <= byte_count + 1;
                            end if;
                        end if;
                    when SEND_HEADER =>
                        if m_hdr_ready = '1' then
                            state <= SEND_PAYLOAD;
                        end if;
                    when SEND_PAYLOAD =>
                        if s_axis_tvalid = '1' and m_axis_tready = '1' and s_axis_tlast = '1' then
                            state <= READ_HEADER;
                            byte_count <= 0;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
    begin
        s_axis_tready <= '0';
        m_hdr_valid <= '0';
        m_axis_tdata  <= (others => '0');
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';
        case state is
            when READ_HEADER =>
                s_axis_tready <= '1';
            when SEND_HEADER =>
                m_hdr_valid <= '1';
            when SEND_PAYLOAD =>
                m_axis_tdata  <= s_axis_tdata;
                m_axis_tvalid <= s_axis_tvalid;
                m_axis_tlast  <= s_axis_tlast;
                s_axis_tready <= m_axis_tready;
        end case;
    end process;

end architecture;

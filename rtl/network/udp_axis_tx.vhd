library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity udp_axis_tx is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- Input UDP header
        s_hdr_dest_mac  : in  std_logic_vector(47 downto 0);
        s_hdr_dest_ip   : in  std_logic_vector(31 downto 0);
        s_hdr_src_port  : in  std_logic_vector(15 downto 0);
        s_hdr_dest_port : in  std_logic_vector(15 downto 0);
        s_hdr_length    : in  std_logic_vector(15 downto 0);
        s_hdr_valid     : in  std_logic;
        s_hdr_ready     : out std_logic;

        -- Input UDP payload
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Output IPv4 header
        m_hdr_dest_mac : out std_logic_vector(47 downto 0);
        m_hdr_dest_ip  : out std_logic_vector(31 downto 0);
        m_hdr_protocol : out std_logic_vector(7 downto 0);
        m_hdr_length   : out std_logic_vector(15 downto 0);
        m_hdr_valid    : out std_logic;
        m_hdr_ready    : in  std_logic;

        -- Output IPv4 payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of udp_axis_tx is
    type state_t is (IDLE, SEND_IP_HEADER, SEND_UDP_HEADER, SEND_PAYLOAD, DROP_PAYLOAD);
    signal state : state_t := IDLE;
    signal header_reg : std_logic_vector(63 downto 0);
    signal dest_mac   : std_logic_vector(47 downto 0);
    signal dest_ip    : std_logic_vector(31 downto 0);
    signal udp_length : std_logic_vector(15 downto 0);
    signal byte_count : natural range 0 to 7 := 0;

begin
    m_hdr_dest_mac <= dest_mac;
    m_hdr_dest_ip  <= dest_ip;
    m_hdr_protocol <= x"11";
    m_hdr_length   <= udp_length;
    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                header_reg <= (others => '0');
                dest_mac   <= (others => '0');
                dest_ip    <= (others => '0');
                udp_length <= (others => '0');
                byte_count <= 0;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            if unsigned(s_hdr_length) > 0 and unsigned(s_hdr_length) <= 1472 then
                                dest_mac <= s_hdr_dest_mac;
                                dest_ip  <= s_hdr_dest_ip;
                                udp_length <= std_logic_vector(unsigned(s_hdr_length) + 8);
                                header_reg <= s_hdr_src_port & s_hdr_dest_port & std_logic_vector(unsigned(s_hdr_length) + 8) & x"0000"; -- UDP checksum disabled
                                state <= SEND_IP_HEADER;
                            else
                                state <= DROP_PAYLOAD;
                            end if;
                        end if;
                    when SEND_IP_HEADER =>
                        if m_hdr_ready = '1' then
                            byte_count <= 0;
                            state <= SEND_UDP_HEADER;
                        end if;
                    when SEND_UDP_HEADER =>
                        if m_axis_tvalid = '1' and m_axis_tready = '1' then
                            header_reg <= header_reg(55 downto 0) & x"00";
                            if byte_count = 7 then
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
                    when DROP_PAYLOAD =>
                        if s_axis_tvalid = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic : process(all)
    begin
        s_hdr_ready   <= '0';
        s_axis_tready <= '0';
        m_hdr_valid   <= '0';
        m_axis_tdata  <= (others => '0');
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';
        case state is
            when IDLE =>
                s_hdr_ready <= '1';
            when SEND_IP_HEADER =>
                m_hdr_valid <= '1';
            when SEND_UDP_HEADER =>
                m_axis_tdata  <= header_reg(63 downto 56);
                m_axis_tvalid <= '1';
            when SEND_PAYLOAD =>
                m_axis_tdata  <= s_axis_tdata;
                m_axis_tvalid <= s_axis_tvalid;
                m_axis_tlast  <= s_axis_tlast;
                s_axis_tready <= m_axis_tready;
            when DROP_PAYLOAD =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

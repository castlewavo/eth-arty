library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity udp_echo is
    generic (LOCAL_PORT : std_logic_vector(15 downto 0) := x"1388");
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- Input UDP header
        s_hdr_src_mac   : in  std_logic_vector(47 downto 0);
        s_hdr_src_ip    : in  std_logic_vector(31 downto 0);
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
        s_axis_tuser  : in  std_logic;

        -- Output UDP header
        m_hdr_dest_mac  : out std_logic_vector(47 downto 0);
        m_hdr_dest_ip   : out std_logic_vector(31 downto 0);
        m_hdr_src_port  : out std_logic_vector(15 downto 0);
        m_hdr_dest_port : out std_logic_vector(15 downto 0);
        m_hdr_length    : out std_logic_vector(15 downto 0);
        m_hdr_valid     : out std_logic;
        m_hdr_ready     : in  std_logic;

        -- Output UDP payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of udp_echo is

    type state_t is (IDLE, RECEIVE_MESSAGE, SEND_HEADER, SEND_MESSAGE, DROP_MESSAGE);
    signal state : state_t := IDLE;

    type buffer_t is array (0 to 1471) of std_logic_vector(7 downto 0);
    signal message_buffer : buffer_t;

    signal dest_mac  : std_logic_vector(47 downto 0);
    signal dest_ip   : std_logic_vector(31 downto 0);
    signal dest_port : std_logic_vector(15 downto 0);

    signal message_length : natural range 0 to 1472;
    signal byte_index     : natural range 0 to 1471;

begin
    m_hdr_dest_mac  <= dest_mac;
    m_hdr_dest_ip   <= dest_ip;
    m_hdr_src_port  <= LOCAL_PORT;
    m_hdr_dest_port <= dest_port;
    m_hdr_length <= std_logic_vector(to_unsigned(message_length, 16));
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                dest_mac  <= (others => '0');
                dest_ip   <= (others => '0');
                dest_port <= (others => '0');
                message_length <= 0;
                byte_index <= 0;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            if s_hdr_dest_port = LOCAL_PORT and unsigned(s_hdr_length) > 0 and unsigned(s_hdr_length) <= 1472 then
                                dest_mac  <= s_hdr_src_mac;
                                dest_ip   <= s_hdr_src_ip;
                                dest_port <= s_hdr_src_port;
                                message_length <= to_integer(unsigned(s_hdr_length));
                                byte_index <= 0;
                                state <= RECEIVE_MESSAGE;
                            else
                                state <= DROP_MESSAGE;
                            end if;
                        end if;
                    when RECEIVE_MESSAGE =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            message_buffer(byte_index) <= s_axis_tdata;
                            if s_axis_tlast = '1' then
                                if s_axis_tuser = '0' and byte_index = message_length - 1 then
                                    byte_index <= 0;
                                    state <= SEND_HEADER;
                                else
                                    state <= IDLE;
                                end if;
                            elsif byte_index = message_length - 1 then
                                state <= DROP_MESSAGE;
                            else
                                byte_index <= byte_index + 1;
                            end if;
                        end if;
                    when SEND_HEADER =>
                        if m_hdr_ready = '1' then
                            state <= SEND_MESSAGE;
                        end if;
                    when SEND_MESSAGE =>
                        if m_axis_tvalid = '1' and m_axis_tready = '1' then
                            if byte_index = message_length - 1 then
                                state <= IDLE;
                            else
                                byte_index <= byte_index + 1;
                            end if;
                        end if;
                    when DROP_MESSAGE =>
                        if s_axis_tvalid = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    process(all)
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
            when RECEIVE_MESSAGE =>
                s_axis_tready <= '1';
            when SEND_HEADER =>
                m_hdr_valid <= '1';
            when SEND_MESSAGE =>
                m_axis_tvalid <= '1';
                m_axis_tdata <= message_buffer(byte_index);
                if byte_index = message_length - 1 then
                    m_axis_tlast <= '1';
                end if;
            when DROP_MESSAGE =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

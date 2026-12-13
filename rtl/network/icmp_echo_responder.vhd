library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity icmp_echo_responder is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- Input IPv4 header
        s_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        s_hdr_src_ip   : in  std_logic_vector(31 downto 0);
        s_hdr_dest_ip  : in  std_logic_vector(31 downto 0);
        s_hdr_protocol : in  std_logic_vector(7 downto 0);
        s_hdr_length   : in  std_logic_vector(15 downto 0);
        s_hdr_valid    : in  std_logic;
        s_hdr_ready    : out std_logic;

        -- Input IPv4 payload
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;
        s_axis_tuser  : in  std_logic;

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

architecture rtl of icmp_echo_responder is

    type state_t is (IDLE, RECEIVE_MESSAGE, CHECK_MESSAGE, SEND_HEADER, SEND_MESSAGE, DROP_MESSAGE);
    signal state : state_t := IDLE;

    type buffer_t is array (0 to 1479) of std_logic_vector(7 downto 0);
    signal message_buffer : buffer_t;

    signal dest_mac : std_logic_vector(47 downto 0);
    signal dest_ip  : std_logic_vector(31 downto 0);

    signal message_length : natural range 0 to 1480;
    signal byte_index     : natural range 0 to 1479;

    signal rx_sum : unsigned(15 downto 0);
    signal tx_sum : unsigned(15 downto 0);

    signal reply_checksum : std_logic_vector(15 downto 0);

    function checksum_add(acc  : unsigned(15 downto 0); word : unsigned(15 downto 0)) return unsigned is
        variable result : unsigned(16 downto 0);
    begin
        result := resize(acc, 17) + resize(word, 17);
        result := resize(result(15 downto 0), 17) + resize(result(16 downto 16), 17);
        return result(15 downto 0);
    end function;

begin
    m_hdr_dest_mac <= dest_mac;
    m_hdr_dest_ip  <= dest_ip;
    m_hdr_protocol <= x"01";

    m_hdr_length <= std_logic_vector(to_unsigned(message_length, 16));

    process(clk)
        variable word_value : unsigned(15 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                dest_mac <= (others => '0');
                dest_ip  <= (others => '0');
                message_length <= 0;
                byte_index <= 0;
                rx_sum <= (others => '0');
                tx_sum <= (others => '0');
                reply_checksum <= (others => '0');
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            if s_hdr_protocol = x"01" and unsigned(s_hdr_length) >= 8 and unsigned(s_hdr_length) <= 1480 then
                                dest_mac <= s_hdr_src_mac;
                                dest_ip  <= s_hdr_src_ip;
                                message_length <=to_integer(unsigned(s_hdr_length));
                                byte_index <= 0;
                                rx_sum <= (others => '0');
                                tx_sum <= (others => '0');
                                state <= RECEIVE_MESSAGE;
                            else
                                state <= DROP_MESSAGE;
                            end if;
                        end if;
                    when RECEIVE_MESSAGE =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            message_buffer(byte_index) <= s_axis_tdata;
                            if byte_index mod 2 = 0 then
                                word_value := shift_left(resize(unsigned(s_axis_tdata), 16), 8);
                            else
                                word_value := resize(unsigned(s_axis_tdata), 16);
                            end if;
                            -- Checksum of incoming request
                            rx_sum <= checksum_add(rx_sum, word_value);
                            -- Checksum of outgoing reply
                            if byte_index /= 0 and byte_index /= 2 and byte_index /= 3 then
                                tx_sum <= checksum_add(tx_sum, word_value);
                            end if;
                            if s_axis_tlast = '1' then
                                if s_axis_tuser = '0' and byte_index = message_length - 1 then
                                    state <= CHECK_MESSAGE;
                                else
                                    state <= IDLE;
                                end if;
                            elsif byte_index = message_length - 1 then
                                state <= DROP_MESSAGE;
                            else
                                byte_index <= byte_index + 1;
                            end if;
                        end if;
                    when CHECK_MESSAGE =>
                        if message_buffer(0) = x"08" and message_buffer(1) = x"00" and rx_sum = x"FFFF" then
                            reply_checksum <= std_logic_vector(not tx_sum);
                            byte_index <= 0;
                            state <= SEND_HEADER;
                        else
                            state <= IDLE;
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
            when CHECK_MESSAGE =>
                null;
            when SEND_HEADER =>
                m_hdr_valid <= '1';
            when SEND_MESSAGE =>
                m_axis_tvalid <= '1';
                case byte_index is
                    when 0 =>
                        -- ICMP echo reply type
                        m_axis_tdata <= x"00";
                    when 2 =>
                        m_axis_tdata <= reply_checksum(15 downto 8);
                    when 3 =>
                        m_axis_tdata <= reply_checksum(7 downto 0);
                    when others =>
                        m_axis_tdata <= message_buffer(byte_index);
                end case;
                if byte_index = message_length - 1 then
                    m_axis_tlast <= '1';
                end if;
            when DROP_MESSAGE =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

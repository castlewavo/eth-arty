library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity udp_axis_rx is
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

        -- Decoded UDP header
        m_hdr_src_mac   : out std_logic_vector(47 downto 0);
        m_hdr_src_ip    : out std_logic_vector(31 downto 0);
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
        m_axis_tlast  : out std_logic;
        m_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of udp_axis_rx is

    type state_t is (IDLE, READ_HEADER, CHECK_HEADER, SEND_HEADER, SEND_PAYLOAD, DROP_PACKET);
    signal state : state_t := IDLE;

    signal header_reg : std_logic_vector(63 downto 0);

    signal src_mac : std_logic_vector(47 downto 0);
    signal src_ip  : std_logic_vector(31 downto 0);
    signal dest_ip : std_logic_vector(31 downto 0);

    signal ip_length  : unsigned(15 downto 0);
    signal udp_length : unsigned(15 downto 0);

    signal byte_count : natural range 0 to 7 := 0;
    signal payload_remaining : natural range 0 to 1472 := 0;

begin

    udp_length <= unsigned(header_reg(31 downto 16));

    m_hdr_src_mac  <= src_mac;
    m_hdr_src_ip   <= src_ip;
    m_hdr_dest_ip  <= dest_ip;

    m_hdr_src_port  <= header_reg(63 downto 48);
    m_hdr_dest_port <= header_reg(47 downto 32);

    m_hdr_length <= std_logic_vector(to_unsigned(payload_remaining, 16));

    state_machine : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                header_reg <= (others => '0');
                src_mac <= (others => '0');
                src_ip  <= (others => '0');
                dest_ip <= (others => '0');
                ip_length <= (others => '0');
                byte_count <= 0;
                payload_remaining <= 0;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            src_mac <= s_hdr_src_mac;
                            src_ip  <= s_hdr_src_ip;
                            dest_ip <= s_hdr_dest_ip;
                            ip_length <= unsigned(s_hdr_length);

                            byte_count <= 0;
                            header_reg <= (others => '0');
                            if s_hdr_protocol = x"11" then
                                state <= READ_HEADER;
                            else
                                state <= DROP_PACKET;
                            end if;
                        end if;

                    when READ_HEADER =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            header_reg <= header_reg(55 downto 0) & s_axis_tdata;
                            if s_axis_tlast = '1' then
                                -- Truncated header or missing UDP payload
                                state <= IDLE;
                            elsif byte_count = 7 then
                                state <= CHECK_HEADER;
                            else
                                byte_count <= byte_count + 1;
                            end if;
                        end if;
                    when CHECK_HEADER =>
                        if udp_length > 8 and udp_length <= 1480 and udp_length = ip_length then
                            payload_remaining <= to_integer(udp_length) - 8;
                            state <= SEND_HEADER;
                        else
                            state <= DROP_PACKET;
                        end if;
                    when SEND_HEADER =>
                        if m_hdr_ready = '1' then
                            state <= SEND_PAYLOAD;
                        end if;
                    when SEND_PAYLOAD =>
                        if s_axis_tvalid = '1' and m_axis_tready = '1' then
                            if s_axis_tlast = '1' then
                                payload_remaining <= 0;
                                state <= IDLE;
                            elsif payload_remaining = 1 then
                                payload_remaining <= 0;
                                state <= DROP_PACKET;
                            else
                                payload_remaining <= payload_remaining - 1;
                            end if;
                        end if;
                    when DROP_PACKET =>
                        if s_axis_tvalid = '1'
                            and s_axis_tready = '1'
                            and s_axis_tlast = '1' then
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
        m_axis_tuser  <= '0';
        case state is
            when IDLE =>
                s_hdr_ready <= '1';
            when READ_HEADER =>
                s_axis_tready <= '1';
            when CHECK_HEADER =>
                null;
            when SEND_HEADER =>
                m_hdr_valid <= '1';
            when SEND_PAYLOAD =>
                m_axis_tdata  <= s_axis_tdata;
                m_axis_tvalid <= s_axis_tvalid;
                s_axis_tready <= m_axis_tready;
                if payload_remaining = 1 or s_axis_tlast = '1' then
                    m_axis_tlast <= '1';
                end if;
                m_axis_tuser <= s_axis_tuser;
                -- Premature or unexpected end of packet
                if s_axis_tlast = '1' and payload_remaining > 1 then
                    m_axis_tuser <= '1';
                elsif payload_remaining = 1 and s_axis_tlast = '0' then
                    m_axis_tuser <= '1';
                end if;
            when DROP_PACKET =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

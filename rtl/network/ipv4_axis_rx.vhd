library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.checksum_pkg.all;

entity ipv4_axis_rx is
    generic (
        LOCAL_IP : std_logic_vector(31 downto 0) := x"C0A80A02"
    );
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- Input eth header
        s_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        s_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        s_hdr_eth_type : in  std_logic_vector(15 downto 0);
        s_hdr_valid    : in  std_logic;
        s_hdr_ready    : out std_logic;

        -- Input eth payload
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Decoded IPv4 header
        m_hdr_src_mac  : out std_logic_vector(47 downto 0);
        m_hdr_src_ip   : out std_logic_vector(31 downto 0);
        m_hdr_dest_ip  : out std_logic_vector(31 downto 0);
        m_hdr_protocol : out std_logic_vector(7 downto 0);
        m_hdr_length   : out std_logic_vector(15 downto 0);
        m_hdr_valid    : out std_logic;
        m_hdr_ready    : in  std_logic;

        -- Output IPv4 payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic;

        -- Truncated IP packet
        m_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of ipv4_axis_rx is

    type state_t is (IDLE, READ_HEADER, CHECK_HEADER, SEND_HEADER, SEND_PAYLOAD, DROP_FRAME);
    signal state : state_t := IDLE;

    signal header_reg : std_logic_vector(159 downto 0);
    signal src_mac : std_logic_vector(47 downto 0);
    signal byte_count : natural range 0 to 19 := 0;
    signal payload_remaining : natural range 0 to 1480 := 0;
    signal total_length : unsigned(15 downto 0);
    signal checksum_sum : unsigned(15 downto 0);

begin

    total_length <= unsigned(header_reg(143 downto 128));
    checksum_sum <= header_checksum(header_reg);

    m_hdr_src_mac  <= src_mac;
    m_hdr_src_ip   <= header_reg(63 downto 32);
    m_hdr_dest_ip  <= header_reg(31 downto 0);
    m_hdr_protocol <= header_reg(87 downto 80);

    m_hdr_length <= std_logic_vector(to_unsigned(payload_remaining, 16));

    state_machine : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
                header_reg <= (others => '0');
                src_mac <= (others => '0');
                byte_count <= 0;
                payload_remaining <= 0;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            src_mac <= s_hdr_src_mac;
                            byte_count <= 0;
                            header_reg <= (others => '0');
                            if s_hdr_eth_type = x"0800" then
                                state <= READ_HEADER;
                            else
                                state <= DROP_FRAME;
                            end if;
                        end if;
                    when READ_HEADER =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            header_reg <= header_reg(151 downto 0) & s_axis_tdata;
                            if s_axis_tlast = '1' then
                                -- Missing IP paylod/truncated header
                                state <= IDLE;
                            elsif byte_count = 19 then
                                state <= CHECK_HEADER;
                            else
                                byte_count <= byte_count + 1;
                            end if;
                        end if;
                    when CHECK_HEADER =>
                        if header_reg(159 downto 152) = x"45" and total_length > 20 and total_length <= 1500 and checksum_sum = x"FFFF" and header_reg(31 downto 0) = LOCAL_IP and header_reg(109 downto 96) = "00000000000000" and header_reg(95 downto 88) /= x"00" then
                            payload_remaining <= to_integer(total_length) - 20;
                            state <= SEND_HEADER;
                        else
                            state <= DROP_FRAME;
                        end if;
                    when SEND_HEADER =>
                        if m_hdr_ready = '1' then
                            state <= SEND_PAYLOAD;
                        end if;
                    when SEND_PAYLOAD =>
                        if s_axis_tvalid = '1' and m_axis_tready = '1' then
                            if s_axis_tlast = '1' then
                                -- End of eth frame
                                payload_remaining <= 0;
                                state <= IDLE;
                            elsif payload_remaining = 1 then
                                -- End of IP packet, remaiing  bytes are eth padding
                                payload_remaining <= 0;
                                state <= DROP_FRAME;
                            else
                                payload_remaining <= payload_remaining - 1;
                            end if;
                        end if;
                    when DROP_FRAME =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' and s_axis_tlast = '1' then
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
                -- premature end of packet
                if s_axis_tlast = '1' and payload_remaining > 1 then
                    m_axis_tuser <= '1';
                end if;
            when DROP_FRAME =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

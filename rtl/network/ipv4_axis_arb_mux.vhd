library ieee;
use ieee.std_logic_1164.all;

entity ipv4_axis_arb_mux is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- ICMP header
        icmp_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        icmp_hdr_dest_ip  : in  std_logic_vector(31 downto 0);
        icmp_hdr_protocol : in  std_logic_vector(7 downto 0);
        icmp_hdr_length   : in  std_logic_vector(15 downto 0);
        icmp_hdr_valid    : in  std_logic;
        icmp_hdr_ready    : out std_logic;

        -- ICMP payload
        icmp_axis_tdata  : in  std_logic_vector(7 downto 0);
        icmp_axis_tvalid : in  std_logic;
        icmp_axis_tready : out std_logic;
        icmp_axis_tlast  : in  std_logic;

        -- UDP header
        udp_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        udp_hdr_dest_ip  : in  std_logic_vector(31 downto 0);
        udp_hdr_protocol : in  std_logic_vector(7 downto 0);
        udp_hdr_length   : in  std_logic_vector(15 downto 0);
        udp_hdr_valid    : in  std_logic;
        udp_hdr_ready    : out std_logic;

        -- UDP payload
        udp_axis_tdata  : in  std_logic_vector(7 downto 0);
        udp_axis_tvalid : in  std_logic;
        udp_axis_tready : out std_logic;
        udp_axis_tlast  : in  std_logic;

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

architecture rtl of ipv4_axis_arb_mux is

    type state_t is (
        IDLE,
        ICMP_HEADER,
        ICMP_PAYLOAD,
        UDP_HEADER,
        UDP_PAYLOAD
    );

    signal state : state_t := IDLE;

begin

    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
            else
                case state is
                    when IDLE =>
                        -- Fixed priority, ICMP first
                        if icmp_hdr_valid = '1' then
                            state <= ICMP_HEADER;
                        elsif udp_hdr_valid = '1' then
                            state <= UDP_HEADER;
                        end if;

                    when ICMP_HEADER =>
                        if icmp_hdr_valid = '1' and m_hdr_ready = '1' then
                            state <= ICMP_PAYLOAD;
                        end if;

                    when UDP_HEADER =>
                        if udp_hdr_valid = '1' and m_hdr_ready = '1' then
                            state <= UDP_PAYLOAD;
                        end if;

                    when ICMP_PAYLOAD =>
                        if icmp_axis_tvalid = '1' and m_axis_tready = '1' and icmp_axis_tlast = '1' then
                            state <= IDLE;
                        end if;

                    when UDP_PAYLOAD =>
                        if udp_axis_tvalid = '1' and m_axis_tready = '1' and udp_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
    begin
        icmp_hdr_ready   <= '0';
        icmp_axis_tready <= '0';
        udp_hdr_ready    <= '0';
        udp_axis_tready  <= '0';

        m_hdr_dest_mac <= (others => '0');
        m_hdr_dest_ip  <= (others => '0');
        m_hdr_protocol <= (others => '0');
        m_hdr_length   <= (others => '0');
        m_hdr_valid    <= '0';

        m_axis_tdata  <= (others => '0');
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';

        case state is
            when IDLE =>
                null;

            when ICMP_HEADER =>
                m_hdr_dest_mac <= icmp_hdr_dest_mac;
                m_hdr_dest_ip  <= icmp_hdr_dest_ip;
                m_hdr_protocol <= icmp_hdr_protocol;
                m_hdr_length   <= icmp_hdr_length;
                m_hdr_valid    <= icmp_hdr_valid;
                icmp_hdr_ready <= m_hdr_ready;

            when ICMP_PAYLOAD =>
                m_axis_tdata     <= icmp_axis_tdata;
                m_axis_tvalid    <= icmp_axis_tvalid;
                m_axis_tlast     <= icmp_axis_tlast;
                icmp_axis_tready <= m_axis_tready;

            when UDP_HEADER =>
                m_hdr_dest_mac <= udp_hdr_dest_mac;
                m_hdr_dest_ip  <= udp_hdr_dest_ip;
                m_hdr_protocol <= udp_hdr_protocol;
                m_hdr_length   <= udp_hdr_length;
                m_hdr_valid    <= udp_hdr_valid;
                udp_hdr_ready  <= m_hdr_ready;

            when UDP_PAYLOAD =>
                m_axis_tdata    <= udp_axis_tdata;
                m_axis_tvalid   <= udp_axis_tvalid;
                m_axis_tlast    <= udp_axis_tlast;
                udp_axis_tready <= m_axis_tready;
        end case;
    end process;

end architecture;

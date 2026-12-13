library ieee;
use ieee.std_logic_1164.all;

entity eth_axis_arb_mux is
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- ARP header
        arp_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        arp_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        arp_hdr_eth_type : in  std_logic_vector(15 downto 0);
        arp_hdr_valid    : in  std_logic;
        arp_hdr_ready    : out std_logic;

        -- ARP payload
        arp_axis_tdata  : in  std_logic_vector(7 downto 0);
        arp_axis_tvalid : in  std_logic;
        arp_axis_tready : out std_logic;
        arp_axis_tlast  : in  std_logic;

        -- IPv4 header
        ip_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        ip_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        ip_hdr_eth_type : in  std_logic_vector(15 downto 0);
        ip_hdr_valid    : in  std_logic;
        ip_hdr_ready    : out std_logic;

        -- IPv4 payload
        ip_axis_tdata  : in  std_logic_vector(7 downto 0);
        ip_axis_tvalid : in  std_logic;
        ip_axis_tready : out std_logic;
        ip_axis_tlast  : in  std_logic;

        -- Output eth header
        m_hdr_dest_mac : out std_logic_vector(47 downto 0);
        m_hdr_src_mac  : out std_logic_vector(47 downto 0);
        m_hdr_eth_type : out std_logic_vector(15 downto 0);
        m_hdr_valid    : out std_logic;
        m_hdr_ready    : in  std_logic;

        -- Output eth payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of eth_axis_arb_mux is
    type state_t is (IDLE, ARP_HEADER, ARP_PAYLOAD, IP_HEADER, IP_PAYLOAD);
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
                        -- Fixed priority, ARP first
                        if arp_hdr_valid = '1' then
                            state <= ARP_HEADER;
                        elsif ip_hdr_valid = '1' then
                            state <= IP_HEADER;
                        end if;
                    when ARP_HEADER =>
                        if arp_hdr_valid = '1' and m_hdr_ready = '1' then
                            state <= ARP_PAYLOAD;
                        end if;
                    when IP_HEADER =>
                        if ip_hdr_valid = '1' and m_hdr_ready = '1' then
                            state <= IP_PAYLOAD;
                        end if;
                    when ARP_PAYLOAD =>
                        if arp_axis_tvalid = '1' and m_axis_tready = '1' and arp_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                    when IP_PAYLOAD =>
                        if ip_axis_tvalid = '1' and m_axis_tready = '1' and ip_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
    begin
        arp_hdr_ready   <= '0';
        arp_axis_tready <= '0';
        ip_hdr_ready   <= '0';
        ip_axis_tready <= '0';
        m_hdr_dest_mac <= (others => '0');
        m_hdr_src_mac  <= (others => '0');
        m_hdr_eth_type <= (others => '0');
        m_hdr_valid    <= '0';
        m_axis_tdata  <= (others => '0');
        m_axis_tvalid <= '0';
        m_axis_tlast  <= '0';
        case state is
            when IDLE =>
                null;
            when ARP_HEADER =>
                m_hdr_dest_mac <= arp_hdr_dest_mac;
                m_hdr_src_mac  <= arp_hdr_src_mac;
                m_hdr_eth_type <= arp_hdr_eth_type;
                m_hdr_valid    <= arp_hdr_valid;
                arp_hdr_ready <= m_hdr_ready;
            when ARP_PAYLOAD =>
                m_axis_tdata  <= arp_axis_tdata;
                m_axis_tvalid <= arp_axis_tvalid;
                m_axis_tlast  <= arp_axis_tlast;
                arp_axis_tready <= m_axis_tready;
            when IP_HEADER =>
                m_hdr_dest_mac <= ip_hdr_dest_mac;
                m_hdr_src_mac  <= ip_hdr_src_mac;
                m_hdr_eth_type <= ip_hdr_eth_type;
                m_hdr_valid    <= ip_hdr_valid;
                ip_hdr_ready <= m_hdr_ready;
            when IP_PAYLOAD =>
                m_axis_tdata  <= ip_axis_tdata;
                m_axis_tvalid <= ip_axis_tvalid;
                m_axis_tlast  <= ip_axis_tlast;
                ip_axis_tready <= m_axis_tready;
        end case;
    end process;

end architecture;

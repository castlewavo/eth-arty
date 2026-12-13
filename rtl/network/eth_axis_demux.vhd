library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_axis_demux is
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

        -- ARP header
        arp_hdr_dest_mac : out std_logic_vector(47 downto 0);
        arp_hdr_src_mac  : out std_logic_vector(47 downto 0);
        arp_hdr_eth_type : out std_logic_vector(15 downto 0);
        arp_hdr_valid    : out std_logic;
        arp_hdr_ready    : in  std_logic;

        -- ARP payload
        arp_axis_tdata  : out std_logic_vector(7 downto 0);
        arp_axis_tvalid : out std_logic;
        arp_axis_tready : in  std_logic;
        arp_axis_tlast  : out std_logic;

        -- IPv4 header
        ip_hdr_dest_mac : out std_logic_vector(47 downto 0);
        ip_hdr_src_mac  : out std_logic_vector(47 downto 0);
        ip_hdr_eth_type : out std_logic_vector(15 downto 0);
        ip_hdr_valid    : out std_logic;
        ip_hdr_ready    : in  std_logic;

        -- IPv4 payload
        ip_axis_tdata  : out std_logic_vector(7 downto 0);
        ip_axis_tvalid : out std_logic;
        ip_axis_tready : in  std_logic;
        ip_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of eth_axis_demux is

    type state_t is (IDLE, ROUTE_ARP, ROUTE_IPV4, DROP_FRAME);
    signal state : state_t := IDLE;

    constant ETH_TYPE_ARP  : std_logic_vector(15 downto 0) := x"0806";
    constant ETH_TYPE_IPV4 : std_logic_vector(15 downto 0) := x"0800";

begin
    -- Header connections
    arp_hdr_dest_mac <= s_hdr_dest_mac;
    arp_hdr_src_mac  <= s_hdr_src_mac;
    arp_hdr_eth_type <= s_hdr_eth_type;

    ip_hdr_dest_mac <= s_hdr_dest_mac;
    ip_hdr_src_mac  <= s_hdr_src_mac;
    ip_hdr_eth_type <= s_hdr_eth_type;

    -- Payload connections
    arp_axis_tdata <= s_axis_tdata;
    arp_axis_tlast <= s_axis_tlast;

    ip_axis_tdata <= s_axis_tdata;
    ip_axis_tlast <= s_axis_tlast;

    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then --blocks state machine until tlast
                            case s_hdr_eth_type is
                                when ETH_TYPE_ARP =>
                                    state <= ROUTE_ARP;
                                when ETH_TYPE_IPV4 =>
                                    state <= ROUTE_IPV4;
                                when others =>
                                    state <= DROP_FRAME;
                            end case;
                        end if;
                    when ROUTE_ARP | ROUTE_IPV4 | DROP_FRAME =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    ouytput_logic: process(all)
    begin
        s_hdr_ready   <= '0';
        s_axis_tready <= '0';
        arp_hdr_valid   <= '0';
        arp_axis_tvalid <= '0';
        ip_hdr_valid   <= '0';
        ip_axis_tvalid <= '0';
        case state is
            when IDLE =>
                case s_hdr_eth_type is
                    when ETH_TYPE_ARP =>
                        arp_hdr_valid <= s_hdr_valid;
                        s_hdr_ready   <= arp_hdr_ready;
                    when ETH_TYPE_IPV4 =>
                        ip_hdr_valid <= s_hdr_valid;
                        s_hdr_ready  <= ip_hdr_ready;
                    when others =>
                        s_hdr_ready <= '1';
                end case;
            when ROUTE_ARP =>
                arp_axis_tvalid <= s_axis_tvalid;
                s_axis_tready   <= arp_axis_tready;
            when ROUTE_IPV4 =>
                ip_axis_tvalid <= s_axis_tvalid;
                s_axis_tready  <= ip_axis_tready;
            when DROP_FRAME =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

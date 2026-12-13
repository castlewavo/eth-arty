library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ipv4_axis_demux is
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

        -- ICMP header
        icmp_hdr_src_mac  : out std_logic_vector(47 downto 0);
        icmp_hdr_src_ip   : out std_logic_vector(31 downto 0);
        icmp_hdr_dest_ip  : out std_logic_vector(31 downto 0);
        icmp_hdr_protocol : out std_logic_vector(7 downto 0);
        icmp_hdr_length   : out std_logic_vector(15 downto 0);
        icmp_hdr_valid    : out std_logic;
        icmp_hdr_ready    : in  std_logic;

        -- ICMP payload
        icmp_axis_tdata  : out std_logic_vector(7 downto 0);
        icmp_axis_tvalid : out std_logic;
        icmp_axis_tready : in  std_logic;
        icmp_axis_tlast  : out std_logic;
        icmp_axis_tuser  : out std_logic;

        -- UDP header
        udp_hdr_src_mac  : out std_logic_vector(47 downto 0);
        udp_hdr_src_ip   : out std_logic_vector(31 downto 0);
        udp_hdr_dest_ip  : out std_logic_vector(31 downto 0);
        udp_hdr_protocol : out std_logic_vector(7 downto 0);
        udp_hdr_length   : out std_logic_vector(15 downto 0);
        udp_hdr_valid    : out std_logic;
        udp_hdr_ready    : in  std_logic;

        -- UDP payload
        udp_axis_tdata  : out std_logic_vector(7 downto 0);
        udp_axis_tvalid : out std_logic;
        udp_axis_tready : in  std_logic;
        udp_axis_tlast  : out std_logic;
        udp_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of ipv4_axis_demux is

    type state_t is (IDLE, ROUTE_ICMP, ROUTE_UDP, DROP_PACKET);
    signal state : state_t := IDLE;

    constant PROTOCOL_ICMP : std_logic_vector(7 downto 0) := x"01";
    constant PROTOCOL_UDP  : std_logic_vector(7 downto 0) := x"11";

begin

    -- Header connections
    icmp_hdr_src_mac  <= s_hdr_src_mac;
    icmp_hdr_src_ip   <= s_hdr_src_ip;
    icmp_hdr_dest_ip  <= s_hdr_dest_ip;
    icmp_hdr_protocol <= s_hdr_protocol;
    icmp_hdr_length   <= s_hdr_length;

    udp_hdr_src_mac  <= s_hdr_src_mac;
    udp_hdr_src_ip   <= s_hdr_src_ip;
    udp_hdr_dest_ip  <= s_hdr_dest_ip;
    udp_hdr_protocol <= s_hdr_protocol;
    udp_hdr_length   <= s_hdr_length;

    -- Payload connections
    icmp_axis_tdata <= s_axis_tdata;
    icmp_axis_tlast <= s_axis_tlast;
    icmp_axis_tuser <= s_axis_tuser;

    udp_axis_tdata <= s_axis_tdata;
    udp_axis_tlast <= s_axis_tlast;
    udp_axis_tuser <= s_axis_tuser;

    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state <= IDLE;
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            case s_hdr_protocol is
                                when PROTOCOL_ICMP =>
                                    state <= ROUTE_ICMP;
                                when PROTOCOL_UDP =>
                                    state <= ROUTE_UDP;
                                when others =>
                                    state <= DROP_PACKET;
                            end case;
                        end if;

                    when ROUTE_ICMP | ROUTE_UDP | DROP_PACKET =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
    begin
        s_hdr_ready     <= '0';
        s_axis_tready   <= '0';
        icmp_hdr_valid  <= '0';
        icmp_axis_tvalid <= '0';
        udp_hdr_valid   <= '0';
        udp_axis_tvalid <= '0';

        case state is
            when IDLE =>
                case s_hdr_protocol is
                    when PROTOCOL_ICMP =>
                        icmp_hdr_valid <= s_hdr_valid;
                        s_hdr_ready   <= icmp_hdr_ready;

                    when PROTOCOL_UDP =>
                        udp_hdr_valid <= s_hdr_valid;
                        s_hdr_ready  <= udp_hdr_ready;

                    when others =>
                        s_hdr_ready <= '1';
                end case;

            when ROUTE_ICMP =>
                icmp_axis_tvalid <= s_axis_tvalid;
                s_axis_tready   <= icmp_axis_tready;

            when ROUTE_UDP =>
                udp_axis_tvalid <= s_axis_tvalid;
                s_axis_tready  <= udp_axis_tready;

            when DROP_PACKET =>
                s_axis_tready <= '1';
        end case;
    end process;

end architecture;

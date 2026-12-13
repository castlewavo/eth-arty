library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity arp_responder is
    generic (
        LOCAL_MAC : std_logic_vector(47 downto 0) := x"020000000001";
        LOCAL_IP : std_logic_vector(31 downto 0) := x"C0A80A02"
    );
    port (
        clk : in std_logic;
        rst : in std_logic;

        -- RX eth header
        s_hdr_dest_mac : in  std_logic_vector(47 downto 0);
        s_hdr_src_mac  : in  std_logic_vector(47 downto 0);
        s_hdr_eth_type : in  std_logic_vector(15 downto 0);
        s_hdr_valid    : in  std_logic;
        s_hdr_ready    : out std_logic;

        -- RX eth payload
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- TX eth header
        m_hdr_dest_mac : out std_logic_vector(47 downto 0);
        m_hdr_src_mac  : out std_logic_vector(47 downto 0);
        m_hdr_eth_type : out std_logic_vector(15 downto 0);
        m_hdr_valid    : out std_logic;
        m_hdr_ready    : in  std_logic;

        -- TX eth payload
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end entity;

architecture rtl of arp_responder is

    type state_t is (IDLE, READ_PAYLOAD, CHECK_REQUEST, DROP_FRAME, SEND_HEADER, SEND_PAYLOAD);
    signal state : state_t := IDLE;

    signal byte_count : natural range 0 to 28 := 0;
    signal request_reg : std_logic_vector(223 downto 0);
    signal reply_reg   : std_logic_vector(223 downto 0);
    signal sender_mac : std_logic_vector(47 downto 0);
    signal sender_ip  : std_logic_vector(31 downto 0);

    constant BROADCAST_MAC : std_logic_vector(47 downto 0) := x"FFFFFFFFFFFF";

begin

    sender_mac <= request_reg(159 downto 112);
    sender_ip  <= request_reg(111 downto 80);

    m_hdr_dest_mac <= sender_mac;
    m_hdr_src_mac  <= LOCAL_MAC;
    m_hdr_eth_type <= x"0806";

    state_machine: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state       <= IDLE;
                byte_count  <= 0;
                request_reg <= (others => '0');
                reply_reg   <= (others => '0');
            else
                case state is
                    when IDLE =>
                        if s_hdr_valid = '1' and s_hdr_ready = '1' then
                            byte_count <= 0;
                            request_reg <= (others => '0');
                            if s_hdr_eth_type = x"0806" and (s_hdr_dest_mac = LOCAL_MAC or s_hdr_dest_mac = BROADCAST_MAC) then
                                state <= READ_PAYLOAD;
                            else
                                state <= DROP_FRAME;
                            end if;
                        end if;
                    when READ_PAYLOAD =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' then
                            -- Capture only the first 28 bytes.
                            -- Ignore Ethernet padding.
                            if byte_count < 28 then
                                request_reg <= request_reg(215 downto 0) & s_axis_tdata;
                                byte_count <= byte_count + 1;
                            end if;
                            if s_axis_tlast = '1' then
                                if byte_count >= 27 then
                                    state <= CHECK_REQUEST;
                                else
                                    state <= IDLE;
                                end if;
                            end if;
                        end if;
                    when CHECK_REQUEST =>
                        if request_reg(223 downto 160) = x"0001080006040001" and request_reg(31 downto 0) = LOCAL_IP then
                            reply_reg <=
                                x"0001" &    -- Hardware type: eth
                                x"0800" &    -- Protocol type: ipv4
                                x"06"   &    -- Hardware length: 6
                                x"04"   &    -- Protocol length: 4
                                x"0002" &    -- ARP reply
                                LOCAL_MAC &
                                LOCAL_IP  &
                                sender_mac &
                                sender_ip;
                            byte_count <= 0;
                            state <= SEND_HEADER;
                        else
                            state <= IDLE;
                        end if;
                    when DROP_FRAME =>
                        if s_axis_tvalid = '1' and s_axis_tready = '1' and s_axis_tlast = '1' then
                            state <= IDLE;
                        end if;
                    when SEND_HEADER =>
                        if m_hdr_valid = '1' and m_hdr_ready = '1' then
                            byte_count <= 0;
                            state <= SEND_PAYLOAD;
                        end if;
                    when SEND_PAYLOAD =>
                        if m_axis_tvalid = '1' and m_axis_tready = '1' then
                            reply_reg <= reply_reg(215 downto 0) & x"00";
                            if byte_count = 27 then
                                byte_count <= 0;
                                state <= IDLE;
                            else
                                byte_count <= byte_count + 1;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;

    output_logic: process(all)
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
            when READ_PAYLOAD | DROP_FRAME =>
                s_axis_tready <= '1';
            when CHECK_REQUEST =>
                null;
            when SEND_HEADER =>
                m_hdr_valid <= '1';
            when SEND_PAYLOAD =>
                m_axis_tdata  <= reply_reg(223 downto 216);
                m_axis_tvalid <= '1';
                if byte_count = 27 then
                    m_axis_tlast <= '1';
                end if;
        end case;
    end process;

end architecture;

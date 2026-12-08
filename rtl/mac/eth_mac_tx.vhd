library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_mac_tx is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;

        -- AXI-Stream input
        s_axis_tdata  : in  std_logic_vector(7 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- MII output
        mii_txd       : out std_logic_vector(3 downto 0);
        mii_tx_en     : out std_logic
    );
end entity;

architecture rtl of eth_mac_tx is 

type state_t is (IDLE, PREAMBLE, DATA, PAD, FCS, IFG);
signal state : state_t := IDLE;

signal nibble_sel : std_logic;

signal byte_count : natural range 0 to 1514;
signal pre_count  : natural range 0 to 15;
signal fcs_count  : natural range 0 to 7;
signal ifg_count  : natural range 0 to 23;

signal crc_init    : std_logic;
signal crc_valid   : std_logic;
signal crc_data    : std_logic_vector(7 downto 0);
signal crc_out     : std_logic_vector(31 downto 0);

component eth_crc32
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        crc_init   : in  std_logic;
        data_valid : in  std_logic;
        data_in    : in  std_logic_vector(7 downto 0);
        crc_out    : out std_logic_vector(31 downto 0)
    );
end component;

begin


	crc : eth_crc32 port map (
		clk 	   => clk,
		rst 	   => rst,
		crc_init   => crc_init,
        data_valid => crc_valid,
        data_in    => crc_data,
        crc_out    => crc_out
    );

    crc_init <= '1' when state = PREAMBLE and pre_count = 14 else '0';
    crc_data <= s_axis_tdata when state = DATA else x"00";
	crc_valid <= nibble_sel when (state = PAD) else (s_axis_tvalid and nibble_sel) when (state = DATA) else '0';

	state_machine: process (clk) begin
	if rising_edge(clk) then
        if rst = '1' then
            state <= IDLE;
            pre_count <= 0;
            ifg_count <= 0;
            byte_count <= 0;
			nibble_sel <= '0';
			fcs_count <= 0;
        else
            case state is
                when IDLE =>
                    pre_count <= 0;
                    byte_count <= 0;
                    ifg_count <= 0;
                    nibble_sel <= '0';
                    fcs_count <= 0;
                    if s_axis_tvalid = '1' then
                        state <= PREAMBLE;
                    end if;
                when PREAMBLE =>
                    if pre_count = 15 then
						state <= DATA;
					else
						pre_count <= pre_count + 1;
                    end if;
                when DATA =>
					-- Assume tvalid remains high throughout the frame
					nibble_sel <= not nibble_sel;
					if s_axis_tready = '1' and s_axis_tvalid = '1' then -- axis transaction here
						byte_count <= byte_count + 1;
						if s_axis_tlast = '1' then
							if byte_count < 59 then
								state <= PAD;
								nibble_sel <= '0';
							else
								state <= FCS;
								nibble_sel <= '0';
							end if;
						end if;
					end if;
				when PAD =>
					nibble_sel <= not nibble_sel;

					if nibble_sel = '1' then
						byte_count <= byte_count + 1;

						if byte_count = 59 then
							state <= FCS;
						end if;
					end if;
                when FCS =>
                    if fcs_count = 7 then
                        state <= IFG;
					else
						fcs_count <= fcs_count + 1;
                    end if;
                when IFG =>
                    if ifg_count = 23 then
                        state <= IDLE;
                        pre_count <= 0;
                        ifg_count <= 0;
						byte_count <= 0;
						nibble_sel <= '0';
						fcs_count <= 0;
					else
						ifg_count <= ifg_count + 1;
                    end if;
            end case;
        end if;
    end if;
end process;

	output_logic: process(all) begin -- logic for module output signals

    mii_txd <= (others => '0');
    mii_tx_en <= '0';
    s_axis_tready <= '0';

    case state is
        when PREAMBLE =>
            mii_tx_en <= '1';
            s_axis_tready <= '0';
            if pre_count = 15 then
                mii_txd <= x"D";
            else
                mii_txd <= x"5";
            end if;
         when DATA =>
			mii_tx_en <= '1';
			if nibble_sel = '0' then
				mii_txd <= s_axis_tdata(3 downto 0);
				s_axis_tready <= '0';
			else
				mii_txd <= s_axis_tdata(7 downto 4);
				s_axis_tready <= '1';
			end if;
		when PAD =>
			s_axis_tready <= '0';
			mii_txd <= x"0";
			mii_tx_en <= '1';
		when FCS =>
			case fcs_count is
				when 0 => mii_txd <= crc_out(3 downto 0);
				when 1 => mii_txd <= crc_out(7 downto 4);
				when 2 => mii_txd <= crc_out(11 downto 8);
				when 3 => mii_txd <= crc_out(15 downto 12);
				when 4 => mii_txd <= crc_out(19 downto 16);
				when 5 => mii_txd <= crc_out(23 downto 20);
				when 6 => mii_txd <= crc_out(27 downto 24);
				when 7 => mii_txd <= crc_out(31 downto 28);
				when others => mii_txd <= x"0";
			end case;
			s_axis_tready <= '0';
			mii_tx_en <= '1';
		when IFG =>
			mii_tx_en <= '0';
			mii_txd <= x"0";
			s_axis_tready <= '0';
		when others =>
			mii_tx_en <= '0';
			mii_txd <= x"0";
			s_axis_tready <= '0';
    end case;
end process;

end architecture; 

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eth_crc32 is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        crc_init   : in  std_logic;
        data_valid : in  std_logic;
        data_in    : in  std_logic_vector(7 downto 0);
        crc_out    : out std_logic_vector(31 downto 0)
    );
end entity;

architecture rtl of eth_crc32 is

	constant CRC_POLY : std_logic_vector(31 downto 0) := x"EDB88320";
    signal crc_reg : std_logic_vector(31 downto 0);

    begin

    process(clk)
        variable crc : std_logic_vector(31 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' or crc_init = '1' then
                crc_reg <= x"FFFFFFFF";
            elsif data_valid = '1' then
                crc := crc_reg;
                for i in 0 to 7 loop
                    if (crc(0) xor data_in(i)) = '1' then
                        crc := ('0' & crc(31 downto 1)) xor CRC_POLY;
                    else
                        crc := '0' & crc(31 downto 1);
                    end if;
                end loop;
                crc_reg <= crc;
            end if;
        end if;
    end process;

    crc_out <= not crc_reg;

end architecture;

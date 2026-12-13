library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package checksum_pkg is
    function header_checksum(data : std_logic_vector) return unsigned;
end package;

package body checksum_pkg is

    function header_checksum(data : std_logic_vector) return unsigned is
        alias d : std_logic_vector(data'length-1 downto 0) is data;
        variable acc : unsigned(16 downto 0) := (others => '0');
    begin
        for i in 0 to data'length/16-1 loop
            acc := acc + resize(unsigned(d(d'high-i*16 downto d'high-i*16-15)), 17);
            acc := resize(acc(15 downto 0), 17) + resize(acc(16 downto 16), 17);
        end loop;
        return acc(15 downto 0);
    end function;

end package body;

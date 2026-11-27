-- hex7seg: segment patterns for the 16 input values (active low, order a..g).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_hex7seg is
end entity;

architecture test of tb_hex7seg is
    signal hex    : std_logic_vector(3 downto 0);
    signal a_to_g : std_logic_vector(0 to 6);

    type patterns_t is array (0 to 15) of std_logic_vector(0 to 6);
    constant EXPECTED : patterns_t := (
        "0000001", "1001111", "0010010", "0000110",   -- 0 1 2 3
        "1001100", "0100100", "0100000", "0001111",   -- 4 5 6 7
        "0000000", "0000100", "0001000", "1100000",   -- 8 9 A b
        "0110001", "1000010", "0110000",              -- C d E
        "1111111");                                   -- F: digit switched off (used as a blank)
begin
    dut : entity work.hex7seg port map (hex => hex, a_to_g => a_to_g);

    process
    begin
        for v in 0 to 15 loop
            hex <= std_logic_vector(to_unsigned(v, 4));
            wait for 10 ns;
            assert a_to_g = EXPECTED(v)
                report "hex7seg(" & integer'image(v) & ") = " & to_string(a_to_g) &
                       ", expected " & to_string(EXPECTED(v))
                severity failure;
        end loop;
        report "tb_hex7seg: 16 values OK";
        wait;
    end process;
end architecture;

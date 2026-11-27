-- Simulation-only helpers: read the sprite .coe files used by the Xilinx block ROM IPs.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

package coe_rom_pkg is
    type rom8_t is array (natural range <>) of std_logic_vector(7 downto 0);
    impure function load_coe(path : string; depth : positive) return rom8_t;
end package;

package body coe_rom_pkg is

    function hex_digit(c : character) return integer is
    begin
        case c is
            when '0' to '9' => return character'pos(c) - character'pos('0');
            when 'a' to 'f' => return character'pos(c) - character'pos('a') + 10;
            when 'A' to 'F' => return character'pos(c) - character'pos('A') + 10;
            when others     => return -1;
        end case;
    end function;

    -- Index just after "vector=" in the line, or 0 if absent.
    function data_start(s : string) return natural is
        constant key : string := "vector=";
    begin
        if s'length >= key'length then
            for i in s'low to s'high - key'length + 1 loop
                if s(i to i + key'length - 1) = key then
                    return i + key'length;
                end if;
            end loop;
        end if;
        return 0;
    end function;

    impure function load_coe(path : string; depth : positive) return rom8_t is
        file f        : text open read_mode is path;
        variable l    : line;
        variable rom  : rom8_t(0 to depth - 1) := (others => (others => '0'));
        variable idx  : natural := 0;
        variable acc  : natural := 0;
        variable nd   : natural := 0;
        variable from : natural;
        variable in_data, done : boolean := false;
        variable d    : integer;
    begin
        while not endfile(f) and not done loop
            readline(f, l);
            if l'length > 0 then
                from := l'low;
                if not in_data then
                    from := data_start(l.all);
                    in_data := from /= 0;
                end if;
                if in_data and from <= l'high then
                    for i in from to l'high loop
                        exit when done;
                        d := hex_digit(l(i));
                        if d >= 0 then
                            acc := acc * 16 + d;
                            nd := nd + 1;
                        else
                            if nd > 0 and idx < depth then
                                rom(idx) := std_logic_vector(to_unsigned(acc mod 256, 8));
                                idx := idx + 1;
                            end if;
                            acc := 0;
                            nd := 0;
                            done := l(i) = ';';
                        end if;
                    end loop;
                end if;
                -- a value at the very end of a line
                if in_data and nd > 0 and idx < depth then
                    rom(idx) := std_logic_vector(to_unsigned(acc mod 256, 8));
                    idx := idx + 1;
                    acc := 0;
                    nd := 0;
                end if;
            end if;
        end loop;
        return rom;
    end function;

end package body;

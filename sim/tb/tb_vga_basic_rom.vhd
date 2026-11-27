-- VGA_Basic_ROM (one sprite engine): for every pixel of the 800 x 521 frame, checks that
-- spriteon is high exactly on the sprite's rectangle and that the ROM address points to the
-- right sprite pixel, with the x2 scaling used for the aliens.
-- The first line swept goes through the sprite at pixel-clock speed, for the waveform.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vga_basic_rom is
end entity;

architecture test of tb_vga_basic_rom is
    constant SPR_W     : natural := 50;   -- green alien: 50 x 37 pixels in ROM, displayed x2
    constant SPR_H     : natural := 37;
    constant SCALE : natural := 2;
    constant X     : natural := 40;   -- position written by the C code
    constant Y     : natural := 50;
    constant HBP   : natural := 144;  -- horizontal and vertical back porches of VGA_640_x_480
    constant VBP   : natural := 31;

    signal hc, vc   : std_logic_vector(9 downto 0) := (others => '0');
    signal R1, C1   : unsigned(9 downto 0);
    signal addr     : std_logic_vector(15 downto 0);
    signal spriteon : std_logic;
begin
    R1 <= to_unsigned(Y, 10);
    C1 <= to_unsigned(X, 10);

    dut : entity work.VGA_Basic_ROM
        generic map (SPRITE_W => SPR_W, SPRITE_H => SPR_H, SCALE => SCALE)
        port map (vidon => '1', hc => hc, vc => vc, R1 => R1, C1 => C1, rom_addr4 => addr, spriteon => spriteon);

    process
        variable inside : boolean;
        variable on_count, line : natural := 0;

        procedure check(h, v : natural) is
            variable sx, sy : integer;
        begin
            sx := h - (HBP + X);
            sy := v - (VBP + Y);
            inside := sx >= 0 and sx < SPR_W * SCALE and sy >= 0 and sy < SPR_H * SCALE;
            if inside then
                on_count := on_count + 1;
                assert spriteon = '1'
                    report "spriteon low inside the sprite at " & integer'image(h) & "," & integer'image(v)
                    severity failure;
                assert to_integer(unsigned(addr)) = (sy / SCALE) * SPR_W + sx / SCALE
                    report "wrong ROM address at " & integer'image(h) & "," & integer'image(v) &
                           ": " & integer'image(to_integer(unsigned(addr)))
                    severity failure;
            else
                assert spriteon = '0'
                    report "spriteon high outside the sprite at " & integer'image(h) & "," & integer'image(v)
                    severity failure;
            end if;
        end procedure;
    begin
        -- 1. one line through the middle of the sprite, at 25 MHz (40 ns per pixel)
        line := VBP + Y + 20;
        vc <= std_logic_vector(to_unsigned(line, 10));
        for h in 0 to 799 loop
            hc <= std_logic_vector(to_unsigned(h, 10));
            wait for 40 ns;
            check(h, line);
        end loop;
        on_count := 0;

        -- 2. the whole frame
        for v in 0 to 520 loop
            vc <= std_logic_vector(to_unsigned(v, 10));
            for h in 0 to 799 loop
                hc <= std_logic_vector(to_unsigned(h, 10));
                wait for 1 ns;
                check(h, v);
            end loop;
        end loop;

        assert on_count = SPR_W * SCALE * SPR_H * SCALE
            report integer'image(on_count) & " sprite pixels" severity failure;
        report "tb_vga_basic_rom: 100 x 74 sprite at (40, 50), all " & integer'image(on_count) &
               " pixels and addresses OK";
        wait;
    end process;
end architecture;

-- VGA_640_x_480: 640x480 at 60 Hz with a 25 MHz pixel clock.
-- Checks one full frame: 800 pixels per line, 521 lines, hsync low for 96 pixels,
-- vsync low for 2 lines, 640 visible pixels per line and 480 visible lines.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vga_640_x_480 is
end entity;

architecture test of tb_vga_640_x_480 is
    constant T_PIXEL : time := 40 ns;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal hsync, vsync, vidon : std_logic;
    signal hc, vc : std_logic_vector(9 downto 0);
    signal done  : boolean := false;
begin
    clk <= not clk after T_PIXEL / 2 when not done;

    dut : entity work.VGA_640_x_480
        port map (rst => rst, clk => clk, hsync => hsync, vsync => vsync, hc => hc, vc => vc, vidon => vidon);

    process
        variable line_pixels, hs_low, visible_in_line : natural;
        variable visible_lines, vs_low_lines, lines : natural := 0;
        variable visible_total : natural := 0;
    begin
        wait for 3 * T_PIXEL;
        wait until falling_edge(clk);
        rst <= '0';   -- counters at (0, 0); they start counting on the next rising edge

        for l in 0 to 520 loop
            line_pixels := 0;
            hs_low := 0;
            visible_in_line := 0;
            for p in 0 to 799 loop
                assert to_integer(unsigned(hc)) = p and to_integer(unsigned(vc)) = l
                    report "counter mismatch at line " & integer'image(l) & " pixel " & integer'image(p)
                    severity failure;
                line_pixels := line_pixels + 1;
                if hsync = '0' then hs_low := hs_low + 1; end if;
                if vidon = '1' then visible_in_line := visible_in_line + 1; end if;
                wait until falling_edge(clk);
            end loop;
            assert hs_low = 96 report "hsync low for " & integer'image(hs_low) & " pixels" severity failure;
            if vsync = '0' then vs_low_lines := vs_low_lines + 1; end if;
            if visible_in_line > 0 then
                assert visible_in_line = 640
                    report "line " & integer'image(l) & ": " & integer'image(visible_in_line) & " visible pixels"
                    severity failure;
                visible_lines := visible_lines + 1;
            end if;
            visible_total := visible_total + visible_in_line;
            lines := lines + 1;
        end loop;

        -- the counters wrap: the next frame starts at (0, 0)
        assert unsigned(hc) = 0 and unsigned(vc) = 0 report "no wrap after 521 lines" severity failure;

        assert vs_low_lines = 2 report "vsync low for " & integer'image(vs_low_lines) & " lines" severity failure;
        assert visible_lines = 480 report integer'image(visible_lines) & " visible lines" severity failure;
        assert visible_total = 640 * 480 severity failure;
        report "tb_vga_640_x_480: 800 x 521 frame, 96-pixel hsync, 2-line vsync, 640 x 480 visible OK";
        done <= true;
        wait;
    end process;
end architecture;

-- ahblite_vga, the whole VGA game peripheral: configures the registers over AHB-Lite the way
-- sw/src/main.c does, then records one full frame from the VGA_R/G/B outputs into a PPM image.
-- The Xilinx ROM and clock IPs are replaced by the models in sim/models.
--   SCENE = "title"    : power-on state, title screen
--   SCENE = "gameplay" : start of a game (reset_game in main.c)
--   SCENE = "gameover" : same scene with the game over screen
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use std.env.finish;

library amba3;
use amba3.ahblite.all;

entity tb_ahblite_vga is
    generic (
        SCENE    : string := "gameplay";
        OUT_FILE : string := "frame.ppm"
    );
end entity;

architecture test of tb_ahblite_vga is
    constant T_HCLK : time := 20 ns;   -- 50 MHz bus clock

    signal HCLK    : std_logic := '0';
    signal HRESETn : std_logic := '0';
    signal HSEL    : std_logic := '0';
    signal master  : AHBLite_master := (
        HWRITE => '0', HSIZE => "010", HBURST => "000", HPROT => "0011", HTRANS => "00",
        HMASTLOCK => '0', HADDR => (others => '0'), HWDATA => (others => '0'));
    signal slave_vec : AHBLite_slave_vector;
    signal VGA_R, VGA_G, VGA_B : std_logic_vector(3 downto 0);
    signal HS, VS  : std_logic;
    signal configured, done : boolean := false;

    -- Register offsets (sw/lib/arch/arch_vga.h)
    constant BACKGROUND : natural := 16#00#;
    constant X1 : natural := 16#04#;  constant Y1 : natural := 16#08#;
    constant X2 : natural := 16#0C#;  constant Y2 : natural := 16#10#;
    constant X3 : natural := 16#14#;  constant Y3 : natural := 16#18#;
    constant X4 : natural := 16#1C#;  constant Y4 : natural := 16#20#;
    constant X5 : natural := 16#24#;  constant Y5 : natural := 16#28#;
    constant ALIEN1_ENABLE : natural := 16#2C#;
    constant ALIEN4_ENABLE : natural := 16#30#;
    constant TITLE_ENABLE    : natural := 16#4C#;
    constant GAMEOVER_ENABLE : natural := 16#50#;
    constant WIN_ENABLE      : natural := 16#54#;
    constant HIDE : natural := 700;

    type frame_t is array (0 to 479, 0 to 639) of std_logic_vector(11 downto 0);
begin
    HCLK <= not HCLK after T_HCLK / 2 when not done;

    dut : entity work.ahblite_vga
        port map (
            HRESETn => HRESETn, HCLK => HCLK, HSEL => HSEL, HREADY => '1',
            VGA_R => VGA_R, VGA_G => VGA_G, VGA_B => VGA_B, HS => HS, VS => VS,
            AHBLITE_IN => to_vector(master), AHBLITE_OUT => slave_vec);

    ----------------------------------------------------------------
    -- Bus master: the C program's register writes
    ----------------------------------------------------------------
    bus_master : process
        procedure write_reg(offset : natural; value : natural) is
        begin
            -- address phase
            HSEL <= '1';
            master.HTRANS <= "10";
            master.HWRITE <= '1';
            master.HADDR  <= std_logic_vector(to_unsigned(16#11024000# + offset, 32));
            wait until rising_edge(HCLK);
            -- data phase
            HSEL <= '0';
            master.HTRANS <= "00";
            master.HWRITE <= '0';
            master.HWDATA <= std_logic_vector(to_unsigned(value, 32));
            wait until rising_edge(HCLK);
            assert to_record(slave_vec).HRESP = '0' report "AHB error response" severity failure;
        end procedure;
    begin
        wait for 5 * T_HCLK;
        wait until rising_edge(HCLK);
        HRESETn <= '1';
        wait until rising_edge(HCLK);

        write_reg(BACKGROUND, 16#000#);
        if SCENE = "title" then
            -- main() before the first button press
            write_reg(X1, 40);  write_reg(Y1, 50);
            write_reg(X4, 95);  write_reg(Y4, 140);
            write_reg(X2, HIDE); write_reg(Y2, HIDE);
            write_reg(X3, HIDE); write_reg(Y3, HIDE);
            write_reg(X5, HIDE); write_reg(Y5, HIDE);
            write_reg(ALIEN1_ENABLE, 0);
            write_reg(ALIEN4_ENABLE, 0);
            write_reg(TITLE_ENABLE, 1);
            write_reg(GAMEOVER_ENABLE, 0);
            write_reg(WIN_ENABLE, 0);
        else
            -- reset_game() in main.c
            write_reg(ALIEN1_ENABLE, 16#1F#);
            write_reg(ALIEN4_ENABLE, 16#1F#);
            write_reg(X1, 40);  write_reg(Y1, 50);
            write_reg(X4, 55);  write_reg(Y4, 140);
            write_reg(X2, (640 - 70) / 2); write_reg(Y2, 480 - 32);
            write_reg(X3, HIDE); write_reg(Y3, HIDE);
            write_reg(X5, HIDE); write_reg(Y5, HIDE);
            write_reg(TITLE_ENABLE, 0);
            if SCENE = "gameover" then
                write_reg(GAMEOVER_ENABLE, 1);
            else
                write_reg(GAMEOVER_ENABLE, 0);
            end if;
            write_reg(WIN_ENABLE, 0);
        end if;
        configured <= true;
        wait;
    end process;

    ----------------------------------------------------------------
    -- Monitor: one frame from the VGA outputs
    ----------------------------------------------------------------
    capture : process
        alias clk_vga is << signal .tb_ahblite_vga.dut.clk_vga : std_logic >>;
        alias hc      is << signal .tb_ahblite_vga.dut.hc : std_logic_vector(9 downto 0) >>;
        alias vc      is << signal .tb_ahblite_vga.dut.vc : std_logic_vector(9 downto 0) >>;
        alias vidon   is << signal .tb_ahblite_vga.dut.vidon : std_logic >>;
        variable frame : frame_t;
        variable h, v  : integer;
        variable vis   : std_logic;
        variable started : boolean := false;
        variable pixels  : natural := 0;
        variable hs_falls : natural := 0;
        variable last_hs : std_logic := '1';
        file f : text;
        variable l : line;
    begin
        wait until configured;
        loop
            wait until rising_edge(clk_vga);
            -- coordinates of the pixel being registered on this edge
            h := to_integer(unsigned(hc));
            v := to_integer(unsigned(vc));
            vis := vidon;
            wait for 1 ns;   -- the RGB register output now holds that pixel
            -- The registers are written during line 0 (vertical sync, never visible), so the
            -- first frame is already complete; stop when the counters wrap to the next one.
            exit when started and h = 0 and v = 0;
            started := true;
            if started then
                if vis = '1' then
                    frame(v - 31, h - 144) := VGA_R & VGA_G & VGA_B;
                    pixels := pixels + 1;
                else
                    assert VGA_R & VGA_G & VGA_B = x"000"
                        report "colour outside the visible area at " & integer'image(h) & "," & integer'image(v)
                        severity failure;
                end if;
                if HS = '0' and last_hs = '1' then hs_falls := hs_falls + 1; end if;
            end if;
            last_hs := HS;
        end loop;

        assert pixels = 640 * 480 report integer'image(pixels) & " visible pixels" severity failure;
        assert hs_falls >= 520 report integer'image(hs_falls) & " hsync pulses" severity failure;

        file_open(f, OUT_FILE, write_mode);
        write(l, string'("P3 640 480 15"));
        writeline(f, l);
        for y in 0 to 479 loop
            for x in 0 to 639 loop
                write(l, integer'image(to_integer(unsigned(frame(y, x)(11 downto 8)))) & " " &
                         integer'image(to_integer(unsigned(frame(y, x)(7 downto 4)))) & " " &
                         integer'image(to_integer(unsigned(frame(y, x)(3 downto 0)))) & " ");
            end loop;
            writeline(f, l);
        end loop;
        file_close(f);
        report "tb_ahblite_vga (" & SCENE & "): frame written to " & OUT_FILE;
        done <= true;
        finish;   -- the clock model of the VGA_Clock IP never stops by itself
    end process;
end architecture;

-- Simulation models of the Block Memory Generator ROMs used by ahblite_vga.
-- Same entity names and ports as the generated IPs, synchronous read (1 clock), contents read
-- from the .coe files in ICOBS_light/COE/sprites (paths relative to the repository root).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.coe_rom_pkg.all;

entity coe_rom is
    generic (COE : string; DEPTH : positive; AW : positive);
    port (
        clka  : in  std_logic;
        addra : in  std_logic_vector(AW - 1 downto 0);
        douta : out std_logic_vector(7 downto 0)
    );
end entity;

architecture sim of coe_rom is
    constant ROM : rom8_t(0 to DEPTH - 1) := load_coe(COE, DEPTH);
begin
    process (clka)
        variable a : natural;
    begin
        if rising_edge(clka) then
            if is_x(addra) then
                douta <= (others => '0');
            else
                a := to_integer(unsigned(addra));
                if a < DEPTH then
                    douta <= ROM(a);
                else
                    douta <= (others => '0');
                end if;
            end if;
        end if;
    end process;
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_alien is
    generic (COE : string := "ICOBS_light/COE/sprites/spaceinv1.coe");
    port (
        clka  : in  std_logic;
        addra : in  std_logic_vector(12 downto 0);
        douta : out std_logic_vector(7 downto 0);
        clkb  : in  std_logic;
        addrb : in  std_logic_vector(12 downto 0);
        doutb : out std_logic_vector(7 downto 0)
    );
end entity;

architecture sim of prom_alien is
begin
    A : entity work.coe_rom generic map (COE, 7300, 13) port map (clka, addra, douta);
    B : entity work.coe_rom generic map (COE, 7300, 13) port map (clkb, addrb, doutb);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_sprite2 is
    generic (COE : string := "ICOBS_light/COE/sprites/sprite_shooter.coe");
    port (clka : in std_logic; addra : in std_logic_vector(11 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_sprite2 is
begin
    R : entity work.coe_rom generic map (COE, 2240, 12) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_sprite_lazer is
    generic (COE : string := "ICOBS_light/COE/sprites/lazer_shooter.coe");
    port (clka : in std_logic; addra : in std_logic_vector(8 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_sprite_lazer is
begin
    R : entity work.coe_rom generic map (COE, 390, 9) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_octopus is
    generic (COE : string := "ICOBS_light/COE/sprites/octopus.coe");
    port (clka : in std_logic; addra : in std_logic_vector(10 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_octopus is
begin
    R : entity work.coe_rom generic map (COE, 1950, 11) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_alien_lazer is
    generic (COE : string := "ICOBS_light/COE/sprites/lazer_alien.coe");
    port (clka : in std_logic; addra : in std_logic_vector(8 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_alien_lazer is
begin
    R : entity work.coe_rom generic map (COE, 280, 9) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_title is
    generic (COE : string := "ICOBS_light/COE/sprites/title.coe");
    port (clka : in std_logic; addra : in std_logic_vector(12 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_title is
begin
    R : entity work.coe_rom generic map (COE, 6144, 13) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_game_over is
    generic (COE : string := "ICOBS_light/COE/sprites/game_over.coe");
    port (clka : in std_logic; addra : in std_logic_vector(12 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_game_over is
begin
    R : entity work.coe_rom generic map (COE, 5800, 13) port map (clka, addra, douta);
end architecture;

----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity prom_win is
    generic (COE : string := "ICOBS_light/COE/sprites/win.coe");
    port (clka : in std_logic; addra : in std_logic_vector(10 downto 0); douta : out std_logic_vector(7 downto 0));
end entity;

architecture sim of prom_win is
begin
    R : entity work.coe_rom generic map (COE, 1900, 11) port map (clka, addra, douta);
end architecture;

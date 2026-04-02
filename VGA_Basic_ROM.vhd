library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity VGA_Basic_ROM is
    generic (
        SPRITE_W : integer := 100;
        SPRITE_H : integer := 73;
        SCALE    : integer := 1
    );
    port (
        vidon     : in  STD_LOGIC;
        hc        : in  STD_LOGIC_VECTOR (9 downto 0);
        vc        : in  STD_LOGIC_VECTOR (9 downto 0);
        R1        : in  unsigned(9 downto 0);
        C1        : in  unsigned(9 downto 0);
        rom_addr4 : out std_logic_vector(15 downto 0);
        spriteon  : out STD_LOGIC
    );
end VGA_Basic_ROM;

architecture Behavioral of VGA_Basic_ROM is

    constant hbp : unsigned(9 downto 0) := "0010010000"; -- 144
    constant vbp : unsigned(9 downto 0) := "0000011111"; -- 31

    constant w_disp : unsigned(9 downto 0) := to_unsigned(SPRITE_W * SCALE, 10);
    constant h_disp : unsigned(9 downto 0) := to_unsigned(SPRITE_H * SCALE, 10);

    signal xpix, ypix     : unsigned(9 downto 0);
    signal xpix_small     : unsigned(9 downto 0);
    signal ypix_small     : unsigned(9 downto 0);
    signal rom_addr_s     : unsigned(19 downto 0);

begin

    xpix <= unsigned(hc) - (hbp + C1);
    ypix <= unsigned(vc) - (vbp + R1);

    xpix_small <= to_unsigned(to_integer(xpix) / SCALE, 10);
    ypix_small <= to_unsigned(to_integer(ypix) / SCALE, 10);

    rom_addr_s <= (ypix_small * to_unsigned(SPRITE_W, 10)) + xpix_small;

    rom_addr4 <= std_logic_vector(rom_addr_s(15 downto 0));

    spriteon <= '1' when
        (unsigned(hc) >= C1 + hbp and unsigned(hc) < C1 + hbp + w_disp and
         unsigned(vc) >= R1 + vbp and unsigned(vc) < R1 + vbp + h_disp)
    else '0';

end Behavioral;
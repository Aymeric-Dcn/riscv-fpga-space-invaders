library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity VGA_Basic_ROM is
    Port ( vidon : in STD_LOGIC;
           hc : in STD_LOGIC_VECTOR (9 downto 0);
           vc : in STD_LOGIC_VECTOR (9 downto 0);
           R1 : in unsigned(9 downto 0);
           C1 : in unsigned(9 downto 0);
           rom_addr4: out std_logic_vector(15 DOWNTO 0);
           spriteon: out STD_LOGIC);
end VGA_Basic_ROM;

architecture Behavioral of VGA_Basic_ROM is
constant hbp: unsigned(9 downto 0)		:= "0010010000"; -- horizontal back porch = 128 + 16 = 144 ou 96 + 48
constant vbp: unsigned(9 downto 0)		:= "0000011111"; -- vertical back porch = 2 + 29 = 31

constant w: unsigned(9 downto 0)		:= to_unsigned(240, 10);
constant h: unsigned(9 downto 0)		:= to_unsigned(160, 10);

signal xpix, ypix: unsigned(9 downto 0);
signal rom_addr_s: std_logic_vector(19 downto 0);

begin

xpix <= unsigned(hc) - (hbp + C1);
ypix <= unsigned(vc) - (vbp + R1);

rom_addr_s <= std_logic_vector((ypix*w) + xpix);

rom_addr4 <= rom_addr_s(15 downto 0);

spriteon <= '1' when (unsigned(hc) >= C1+hbp and unsigned(hc) < C1 + hbp + w and
                      unsigned(vc) >= R1+vbp and unsigned(vc) < R1 + vbp + h) 
                     else '0';
                     
--process(spriteon, vidon, M)
--begin
--    red   <= (others => '0');
--    green <= (others => '0');
--    blue  <= (others => '0');

--    if vidon = '1' and spriteon = '1' then
--        red   <= M(11 downto 8);
--        green <= M(7 downto 4);
--        blue  <= M(3 downto 0);
--    end if;
--end process;

end Behavioral;


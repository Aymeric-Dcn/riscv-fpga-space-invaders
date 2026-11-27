-- Simulation model of the VGA_Clock Clocking Wizard IP: a 100 MHz clock and the 25 MHz
-- pixel clock derived from it (in hardware both come from the board's 100 MHz oscillator).
library ieee;
use ieee.std_logic_1164.all;

entity VGA_Clock is
    port (
        reset  : in  std_logic;
        mclk   : in  std_logic;
        clk25  : out std_logic;
        clk100 : out std_logic
    );
end entity;

architecture sim of VGA_Clock is
    signal c100 : std_logic := '0';
    signal c25  : std_logic := '0';
begin
    c100 <= not c100 after 5 ns;

    process (c100)
        variable n : natural range 0 to 1 := 0;
    begin
        if rising_edge(c100) then
            if n = 1 then
                c25 <= not c25;
                n := 0;
            else
                n := n + 1;
            end if;
        end if;
    end process;

    clk100 <= c100;
    clk25  <= c25;
end architecture;

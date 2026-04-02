----------------------------------------------------------------
-- Peripheral Example
-- Theo Soriano
-- Modified for:
--   - sprite1 duplicated 5 times (50x37 stored, displayed x2)
--   - sprite2 single (shooter)
--   - sprite3 single (player laser 10x39 stored, displayed x2)
--   - sprite4 duplicated 5 times (octopus 50x39 stored, displayed x2)
--   - sprite5 single (alien laser 10x28 stored, displayed x2)
----------------------------------------------------------------

library ieee;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library amba3;
use amba3.ahblite.all;

----------------------------------------------------------------
entity ahblite_vga is
port (
    HRESETn     : in  std_logic;
    HCLK        : in  std_logic;

    HSEL        : in  std_logic;
    HREADY      : in  std_logic;

    VGA_R       : out std_logic_vector(3 downto 0);
    VGA_G       : out std_logic_vector(3 downto 0);
    VGA_B       : out std_logic_vector(3 downto 0);

    HS          : out std_logic;
    VS          : out std_logic;

    -- AHB-Lite interface
    AHBLITE_IN  : in  AHBLite_master_vector;
    AHBLITE_OUT : out AHBLite_slave_vector
);
end ahblite_vga;

----------------------------------------------------------------
architecture arch of ahblite_vga is

    signal transfer : std_logic;
    signal invalid  : std_logic;
    signal SlaveIn  : AHBLite_master;
    signal SlaveOut : AHBLite_slave;

    signal address  : std_logic_vector(9 downto 2);
    signal lastaddr : std_logic_vector(9 downto 2);
    signal lastwr   : std_logic;

    signal Background    : std_logic_vector(31 downto 0);
    signal X1_position   : std_logic_vector(31 downto 0);
    signal Y1_position   : std_logic_vector(31 downto 0);
    signal X2_position   : std_logic_vector(31 downto 0);
    signal Y2_position   : std_logic_vector(31 downto 0);
    signal X3_position   : std_logic_vector(31 downto 0);
    signal Y3_position   : std_logic_vector(31 downto 0);
    signal X4_position   : std_logic_vector(31 downto 0);
    signal Y4_position   : std_logic_vector(31 downto 0);
    signal X5_position   : std_logic_vector(31 downto 0);
    signal Y5_position   : std_logic_vector(31 downto 0);
    signal X6_position      : std_logic_vector(31 downto 0);
    signal Y6_position      : std_logic_vector(31 downto 0);
    signal X7_position      : std_logic_vector(31 downto 0);
    signal Y7_position      : std_logic_vector(31 downto 0);
    signal X8_position      : std_logic_vector(31 downto 0);
    signal Y8_position      : std_logic_vector(31 downto 0);

    signal TITLE_ENABLE     : std_logic_vector(31 downto 0);
    signal GAMEOVER_ENABLE  : std_logic_vector(31 downto 0);
    signal WIN_ENABLE       : std_logic_vector(31 downto 0);
    signal ALIEN1_ENABLE : std_logic_vector(31 downto 0);
    signal ALIEN4_ENABLE : std_logic_vector(31 downto 0);
    
    -- correctif pour slack time
    signal rgb_next : std_logic_vector(11 downto 0);
    signal rgb_reg  : std_logic_vector(11 downto 0);
    
    -- correctif affichage
    signal X4_base_clamped : unsigned(9 downto 0);

    ----------------------------------------------------------------
    -- Constants
    ----------------------------------------------------------------
    constant SPRITE1_SPACING : unsigned(9 downto 0) := to_unsigned(110, 10);

    -- Octopus: 50x39 stored, displayed x2
    constant OCTOPUS_SCALE   : integer := 2;
    constant SPRITE4_SPACING : unsigned(9 downto 0) := to_unsigned(110, 10);

    -- sprite2 init = centered at bottom of visible 640x480 area
    -- width = 70, height = 32
    constant INIT_X2 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(285, 32));
    constant INIT_Y2 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(448, 32));

    -- player laser: 10x39 stored, displayed x2 => 20x78
    -- centered relative to sprite2, just above it
    constant INIT_X3 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(310, 32));
    constant INIT_Y3 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(370, 32));

    -- octopus base init
    constant INIT_X4 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(60, 32));
    constant INIT_Y4 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(140, 32));

    -- alien laser hidden by default
    constant INIT_X5 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(700, 32));
    constant INIT_Y5 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(700, 32));
    
        -- title_screen : 240x160 up x2 => 480x320
    constant INIT_X6 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(80, 32));
    constant INIT_Y6 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(80, 32));

    constant INIT_X7 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(120, 32));
    constant INIT_Y7 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(124, 32));
    
    constant INIT_X8 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(120, 32));
    constant INIT_Y8 : std_logic_vector(31 downto 0) := std_logic_vector(to_unsigned(202, 32));
    ----------------------------------------------------------------
    -- Types
    ----------------------------------------------------------------
    type unsigned10_array is array (0 to 4) of unsigned(9 downto 0);
    type slv16_array      is array (0 to 4) of std_logic_vector(15 downto 0);
    type slv12_array      is array (0 to 4) of std_logic_vector(11 downto 0);
    type slv8_array       is array (0 to 4) of std_logic_vector(7 downto 0);
    
    type sl_array         is array (0 to 4) of std_logic;

    ----------------------------------------------------------------
    -- Transparency helpers
    ----------------------------------------------------------------
    function is_whiteish_pixel(pix : std_logic_vector(11 downto 0)) return boolean is
        variable r : unsigned(3 downto 0);
        variable g : unsigned(3 downto 0);
        variable b : unsigned(3 downto 0);
    begin
        r := unsigned(pix(11 downto 8));
        g := unsigned(pix(7 downto 4));
        b := unsigned(pix(3 downto 0));

        if (r >= 14) and (g >= 14) and (b >= 14) then
            return true;
        else
            return false;
        end if;
    end function;



    function is_blackish_pixel(pix : std_logic_vector(11 downto 0)) return boolean is
        variable r : unsigned(3 downto 0);
        variable g : unsigned(3 downto 0);
        variable b : unsigned(3 downto 0);
    begin
        r := unsigned(pix(11 downto 8));
        g := unsigned(pix(7 downto 4));
        b := unsigned(pix(3 downto 0));

        if (r <= 2) and (g <= 2) and (b <= 2) then
            return true;
        else
            return false;
        end if;
    end function;
    
    function clamp10(v : unsigned(9 downto 0)) return unsigned is
begin
    if v > to_unsigned(639, 10) then
        return to_unsigned(639, 10);
    else
        return v;
    end if;
end function;

function is_alien_bg_raw(pix : std_logic_vector(7 downto 0)) return boolean is
begin
    -- fond = 0x99 dans ton COE
    if pix = x"4D" then
        return true;
    else
        return false;
    end if;
end function;

    ----------------------------------------------------------------
    -- Components
    ----------------------------------------------------------------
    component VGA_Basic_ROM
        generic (
            SPRITE_W : integer := 100;
            SPRITE_H : integer := 73;
            SCALE    : integer := 1
        );
        port (
            vidon     : in  std_logic;
            hc        : in  std_logic_vector(9 downto 0);
            vc        : in  std_logic_vector(9 downto 0);
            R1        : in  unsigned(9 downto 0);
            C1        : in  unsigned(9 downto 0);
            rom_addr4 : out std_logic_vector(15 downto 0);
            spriteon  : out std_logic
        );
    end component;

    component VGA_640_x_480 is
        port (
            rst     : in  std_logic;
            clk     : in  std_logic;
            hsync   : out std_logic;
            vsync   : out std_logic;
            hc      : out std_logic_vector(9 downto 0);
            vc      : out std_logic_vector(9 downto 0);
            vidon   : out std_logic
        );
    end component;

    component VGA_Clock is
        port (
            reset   : in  std_logic;
            mclk    : in  std_logic;
            clk25   : out std_logic;
            clk100  : out std_logic
        );
    end component;

    component prom_alien
        port(
    clka  : in  std_logic;
    addra : in  std_logic_vector(12 downto 0);
    douta : out std_logic_vector(7 downto 0);

    clkb  : in  std_logic;
    addrb : in  std_logic_vector(12 downto 0);
    doutb : out std_logic_vector(7 downto 0)
        );
    end component;

    component prom_sprite2
        port(
            clka  : in  std_logic;
            addra : in  std_logic_vector(11 downto 0);
            douta : out std_logic_vector(7 downto 0)
        );
    end component;

    component prom_sprite_lazer
        port(
            clka  : in  std_logic;
            addra : in  std_logic_vector(8 downto 0);
            douta : out std_logic_vector(7 downto 0)
        );
    end component;

    component prom_octopus
        port(
            clka  : in  std_logic;
            addra : in  std_logic_vector(10 downto 0);
            douta : out std_logic_vector(7 downto 0)
        );
    end component;

    component prom_alien_lazer
        port(
            clka  : in  std_logic;
            addra : in  std_logic_vector(8 downto 0);
            douta : out std_logic_vector(7 downto 0)
        );
    end component;
    
component prom_title
    port(
        clka  : in  std_logic;
        addra : in  std_logic_vector(12 downto 0);
        douta : out std_logic_vector(7 downto 0)
    );
end component;
component prom_game_over
    port(
        clka  : in  std_logic;
        addra : in  std_logic_vector(12 downto 0);
        douta : out std_logic_vector(7 downto 0)
    );
end component;

    component prom_win
        port(
            clka  : in  std_logic;
            addra : in  std_logic_vector(10 downto 0);
            douta : out std_logic_vector(7 downto 0)
        );
    end component;
    signal RST, clk_vga, clk100 : std_logic;
    signal hc, vc               : std_logic_vector(9 downto 0);
    signal vidon                : std_logic;

    -- Sprite1 duplicated 5 times
    signal R1        : unsigned10_array;
    signal C1        : unsigned10_array;
    signal M1_raw    : slv8_array;
    signal M1        : slv12_array;
    signal addr1     : slv16_array;
    signal spriteon1 : sl_array;

    -- Sprite2 single (shooter)
    signal R2        : unsigned(9 downto 0);
    signal C2        : unsigned(9 downto 0);
    signal M2_raw    : std_logic_vector(7 downto 0);
    signal M2        : std_logic_vector(11 downto 0);
    signal addr2     : std_logic_vector(15 downto 0);
    signal spriteon2 : std_logic;

    -- Sprite3 single (player laser)
    signal R3        : unsigned(9 downto 0);
    signal C3        : unsigned(9 downto 0);
    signal M3_raw    : std_logic_vector(7 downto 0);
    signal M3        : std_logic_vector(11 downto 0);
    signal addr3     : std_logic_vector(15 downto 0);
    signal spriteon3 : std_logic;

    -- Sprite4 duplicated 5 times (octopus)
    signal R4        : unsigned10_array;
    signal C4        : unsigned10_array;
    signal M4_raw    : slv8_array;
    signal M4        : slv12_array;
    signal addr4     : slv16_array;
    signal spriteon4 : sl_array;

    -- Sprite5 single (alien laser)
    signal R5        : unsigned(9 downto 0);
    signal C5        : unsigned(9 downto 0);
    signal M5_raw    : std_logic_vector(7 downto 0);
    signal M5        : std_logic_vector(11 downto 0);
    signal addr5     : std_logic_vector(15 downto 0);
    signal spriteon5 : std_logic;
    
        -- Sprite6 = title screen
    signal R6        : unsigned(9 downto 0);
    signal C6        : unsigned(9 downto 0);
    signal M6_raw    : std_logic_vector(7 downto 0);
    signal M6        : std_logic_vector(11 downto 0);
    signal addr6     : std_logic_vector(15 downto 0);
    signal spriteon6 : std_logic;

    -- Sprite7 = game over
    signal R7        : unsigned(9 downto 0);
    signal C7        : unsigned(9 downto 0);
    signal M7_raw    : std_logic_vector(7 downto 0);
    signal M7        : std_logic_vector(11 downto 0);
    signal addr7     : std_logic_vector(15 downto 0);
    signal spriteon7 : std_logic;

    -- Sprite8 = win
    signal R8        : unsigned(9 downto 0);
    signal C8        : unsigned(9 downto 0);
    signal M8        : std_logic_vector(11 downto 0);
    signal M8_raw    : std_logic_vector(7 downto 0);
    signal addr8     : std_logic_vector(15 downto 0);
    signal spriteon8 : std_logic;

begin

    AHBLITE_OUT <= to_vector(SlaveOut);
    SlaveIn     <= to_record(AHBLITE_IN);

    transfer <= HSEL and SlaveIn.HTRANS(1) and HREADY;

    invalid <= transfer and
              (SlaveIn.HSIZE(2) or
              (not SlaveIn.HSIZE(1)) or
               SlaveIn.HSIZE(0) or
               SlaveIn.HADDR(1) or
               SlaveIn.HADDR(0));

    address <= SlaveIn.HADDR(address'range);

    ----------------------------------------------------------------
    -- Clock / sync
    ----------------------------------------------------------------
    U_CLOCK : VGA_Clock
    port map(
        reset  => RST,
        mclk   => HCLK,
        clk25  => clk_vga,
        clk100 => clk100
    );

    U_VGA_640_x_480 : VGA_640_x_480
    port map(
        rst   => RST,
        clk   => clk_vga,
        hsync => HS,
        vsync => VS,
        hc    => hc,
        vc    => vc,
        vidon => vidon
    );

    ----------------------------------------------------------------
    -- Sprite1 address generators (5 copies)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_1_0 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 37, SCALE => 2)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R1(0), C1 => C1(0), rom_addr4 => addr1(0), spriteon => spriteon1(0));

    U_VGA_BASIC_ROM_1_1 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 37, SCALE => 2)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R1(1), C1 => C1(1), rom_addr4 => addr1(1), spriteon => spriteon1(1));

    U_VGA_BASIC_ROM_1_2 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 37, SCALE => 2)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R1(2), C1 => C1(2), rom_addr4 => addr1(2), spriteon => spriteon1(2));

    U_VGA_BASIC_ROM_1_3 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 37, SCALE => 2)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R1(3), C1 => C1(3), rom_addr4 => addr1(3), spriteon => spriteon1(3));

    U_VGA_BASIC_ROM_1_4 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 37, SCALE => 2)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R1(4), C1 => C1(4), rom_addr4 => addr1(4), spriteon => spriteon1(4));

    ----------------------------------------------------------------
    -- Sprite2 address generator (single, normal scale)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_2 : VGA_Basic_ROM
    generic map(SPRITE_W => 70, SPRITE_H => 32, SCALE => 1)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R2, C1 => C2, rom_addr4 => addr2, spriteon => spriteon2);

    ----------------------------------------------------------------
    -- Sprite3 address generator (player laser 10x39 displayed x2)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_3 : VGA_Basic_ROM
    generic map(SPRITE_W => 10, SPRITE_H => 39, SCALE => 1)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R3, C1 => C3, rom_addr4 => addr3, spriteon => spriteon3);

    ----------------------------------------------------------------
    -- Sprite4 address generators (5 copies, octopus 50x39 displayed x2)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_4_0 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 39, SCALE => OCTOPUS_SCALE)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R4(0), C1 => C4(0), rom_addr4 => addr4(0), spriteon => spriteon4(0));

    U_VGA_BASIC_ROM_4_1 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 39, SCALE => OCTOPUS_SCALE)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R4(1), C1 => C4(1), rom_addr4 => addr4(1), spriteon => spriteon4(1));

    U_VGA_BASIC_ROM_4_2 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 39, SCALE => OCTOPUS_SCALE)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R4(2), C1 => C4(2), rom_addr4 => addr4(2), spriteon => spriteon4(2));

    U_VGA_BASIC_ROM_4_3 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 39, SCALE => OCTOPUS_SCALE)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R4(3), C1 => C4(3), rom_addr4 => addr4(3), spriteon => spriteon4(3));

    U_VGA_BASIC_ROM_4_4 : VGA_Basic_ROM
    generic map(SPRITE_W => 50, SPRITE_H => 39, SCALE => OCTOPUS_SCALE)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R4(4), C1 => C4(4), rom_addr4 => addr4(4), spriteon => spriteon4(4));

    ----------------------------------------------------------------
    -- Sprite5 address generator (alien laser 10x28 displayed x2)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_5 : VGA_Basic_ROM
    generic map(SPRITE_W => 10, SPRITE_H => 28, SCALE => 1)
    port map(vidon => vidon, hc => hc, vc => vc, R1 => R5, C1 => C5, rom_addr4 => addr5, spriteon => spriteon5);
    
        ----------------------------------------------------------------
    -- Sprite6 = title screen (48x32, displayed x2)
    ----------------------------------------------------------------
U_VGA_BASIC_ROM_6 : VGA_Basic_ROM
generic map(
    SPRITE_W => 96,
    SPRITE_H => 64,
    SCALE    => 5
)
port map(
    vidon     => vidon,
    hc        => hc,
    vc        => vc,
    R1        => R6,
    C1        => C6,
    rom_addr4 => addr6,
    spriteon  => spriteon6
);
     ----------------------------------------------------------------
    -- Sprite7 = game over (100x58, displayed x4)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_7 : VGA_Basic_ROM
    generic map(
        SPRITE_W => 100,
        SPRITE_H => 58,
        SCALE    => 4
    )
    port map(
        vidon     => vidon,
        hc        => hc,
        vc        => vc,
        R1        => R7,
        C1        => C7,
        rom_addr4 => addr7,
        spriteon  => spriteon7
    );

    ----------------------------------------------------------------
    -- Sprite8 = win (100x19, displayed x4)
    ----------------------------------------------------------------
    U_VGA_BASIC_ROM_8 : VGA_Basic_ROM
    generic map(
        SPRITE_W => 100,
        SPRITE_H => 19,
        SCALE    => 4
    )
    port map(
        vidon     => vidon,
        hc        => hc,
        vc        => vc,
        R1        => R8,
        C1        => C8,
        rom_addr4 => addr8,
        spriteon  => spriteon8
    );

    ----------------------------------------------------------------
    -- Sprite ROMs
    ----------------------------------------------------------------
U_prom_alien_0 : prom_alien
port map(
    clka  => clk100,
    addra => addr1(0)(12 downto 0),
    douta => M1_raw(0),

    clkb  => clk100,
    addrb => addr1(1)(12 downto 0),
    doutb => M1_raw(1)
);

U_prom_alien_1 : prom_alien
port map(
    clka  => clk100,
    addra => addr1(2)(12 downto 0),
    douta => M1_raw(2),

    clkb  => clk100,
    addrb => addr1(3)(12 downto 0),
    doutb => M1_raw(3)
);

U_prom_alien_2 : prom_alien
port map(
    clka  => clk100,
    addra => addr1(4)(12 downto 0),
    douta => M1_raw(4),

    clkb  => clk100,
    addrb => (others => '0'),
    doutb => open
);

    U_prom_sprite2 : prom_sprite2
    port map(
        clka  => clk100,
        addra => addr2(11 downto 0),
        douta => M2_raw
    );

    U_prom_sprite_lazer : prom_sprite_lazer
    port map(clka => clk100, addra => addr3(8 downto 0), douta => M3_raw);

    U_prom_octopus_0 : prom_octopus
    port map(clka => clk100, addra => addr4(0)(10 downto 0), douta => M4_raw(0));
    
    U_prom_octopus_1 : prom_octopus
    port map(clka => clk100, addra => addr4(1)(10 downto 0), douta => M4_raw(1));
    
    U_prom_octopus_2 : prom_octopus
    port map(clka => clk100, addra => addr4(2)(10 downto 0), douta => M4_raw(2));
    
    U_prom_octopus_3 : prom_octopus
    port map(clka => clk100, addra => addr4(3)(10 downto 0), douta => M4_raw(3));
    
    U_prom_octopus_4 : prom_octopus
    port map(clka => clk100, addra => addr4(4)(10 downto 0), douta => M4_raw(4));
    
    U_prom_alien_lazer : prom_alien_lazer
    port map(clka => clk100, addra => addr5(8 downto 0), douta => M5_raw);

    U_prom_title_screen : prom_title
    port map(
        clka  => clk100,
        addra => addr6(12 downto 0),
        douta => M6_raw
    );
    
    U_prom_game_over : prom_game_over
    port map(
        clka  => clk100,
        addra => addr7(12 downto 0),
        douta => M7_raw
    );

    U_prom_win : prom_win
    port map(
        clka  => clk100,
        addra => addr8(10 downto 0),
        douta => M8_raw
    );
    ----------------------------------------------------------------
    -- Reset / coordinates
    ----------------------------------------------------------------
    RST <= not HRESETn;
    
-- Conversion RGB332 -> RGB444 pour aliens verts
M1(0) <= M1_raw(0)(7 downto 5) & M1_raw(0)(7 downto 7) &
         M1_raw(0)(4 downto 2) & M1_raw(0)(4 downto 4) &
         M1_raw(0)(1 downto 0) & M1_raw(0)(1 downto 0);

M1(1) <= M1_raw(1)(7 downto 5) & M1_raw(1)(7 downto 7) &
         M1_raw(1)(4 downto 2) & M1_raw(1)(4 downto 4) &
         M1_raw(1)(1 downto 0) & M1_raw(1)(1 downto 0);

M1(2) <= M1_raw(2)(7 downto 5) & M1_raw(2)(7 downto 7) &
         M1_raw(2)(4 downto 2) & M1_raw(2)(4 downto 4) &
         M1_raw(2)(1 downto 0) & M1_raw(2)(1 downto 0);

M1(3) <= M1_raw(3)(7 downto 5) & M1_raw(3)(7 downto 7) &
         M1_raw(3)(4 downto 2) & M1_raw(3)(4 downto 4) &
         M1_raw(3)(1 downto 0) & M1_raw(3)(1 downto 0);

M1(4) <= M1_raw(4)(7 downto 5) & M1_raw(4)(7 downto 7) &
         M1_raw(4)(4 downto 2) & M1_raw(4)(4 downto 4) &
         M1_raw(4)(1 downto 0) & M1_raw(4)(1 downto 0);

-- Conversion RGB332 -> RGB444 pour octopus
M4(0) <= M4_raw(0)(7 downto 5) & M4_raw(0)(7 downto 7) &
         M4_raw(0)(4 downto 2) & M4_raw(0)(4 downto 4) &
         M4_raw(0)(1 downto 0) & M4_raw(0)(1 downto 0);

M4(1) <= M4_raw(1)(7 downto 5) & M4_raw(1)(7 downto 7) &
         M4_raw(1)(4 downto 2) & M4_raw(1)(4 downto 4) &
         M4_raw(1)(1 downto 0) & M4_raw(1)(1 downto 0);

M4(2) <= M4_raw(2)(7 downto 5) & M4_raw(2)(7 downto 7) &
         M4_raw(2)(4 downto 2) & M4_raw(2)(4 downto 4) &
         M4_raw(2)(1 downto 0) & M4_raw(2)(1 downto 0);

M4(3) <= M4_raw(3)(7 downto 5) & M4_raw(3)(7 downto 7) &
         M4_raw(3)(4 downto 2) & M4_raw(3)(4 downto 4) &
         M4_raw(3)(1 downto 0) & M4_raw(3)(1 downto 0);

M4(4) <= M4_raw(4)(7 downto 5) & M4_raw(4)(7 downto 7) &
         M4_raw(4)(4 downto 2) & M4_raw(4)(4 downto 4) &
         M4_raw(4)(1 downto 0) & M4_raw(4)(1 downto 0);

-- Conversion RGB332 -> RGB444 pour shooter
M2 <= M2_raw(7 downto 5) & M2_raw(7 downto 7) &
      M2_raw(4 downto 2) & M2_raw(4 downto 4) &
      M2_raw(1 downto 0) & M2_raw(1 downto 0);

-- Conversion RGB332 -> RGB444 pour title
M6 <= M6_raw(7 downto 5) & M6_raw(7 downto 7) &
      M6_raw(4 downto 2) & M6_raw(4 downto 4) &
      M6_raw(1 downto 0) & M6_raw(1 downto 0);

-- Conversion RGB332 -> RGB444 pour game over
M7 <= M7_raw(7 downto 5) & M7_raw(7 downto 7) &
      M7_raw(4 downto 2) & M7_raw(4 downto 4) &
      M7_raw(1 downto 0) & M7_raw(1 downto 0);

-- Conversion RGB332 -> RGB444 pour win
M8 <= M8_raw(7 downto 5) & M8_raw(7 downto 7) &
      M8_raw(4 downto 2) & M8_raw(4 downto 4) &
      M8_raw(1 downto 0) & M8_raw(1 downto 0);
      
M3 <= M3_raw(7 downto 5) & M3_raw(7 downto 7) &
      M3_raw(4 downto 2) & M3_raw(4 downto 4) &
      M3_raw(1 downto 0) & M3_raw(1 downto 0);
      
M5 <= M5_raw(7 downto 5) & M5_raw(7 downto 7) &
      M5_raw(4 downto 2) & M5_raw(4 downto 4) &
      M5_raw(1 downto 0) & M5_raw(1 downto 0);
    -- sprite1 duplicated 5 times from base X1/Y1
    R1(0) <= unsigned(Y1_position(9 downto 0));
    R1(1) <= unsigned(Y1_position(9 downto 0));
    R1(2) <= unsigned(Y1_position(9 downto 0));
    R1(3) <= unsigned(Y1_position(9 downto 0));
    R1(4) <= unsigned(Y1_position(9 downto 0));

    C1(0) <= unsigned(X1_position(9 downto 0));
    C1(1) <= unsigned(X1_position(9 downto 0)) + SPRITE1_SPACING;
    C1(2) <= unsigned(X1_position(9 downto 0)) + (SPRITE1_SPACING + SPRITE1_SPACING);
    C1(3) <= unsigned(X1_position(9 downto 0)) + (SPRITE1_SPACING + SPRITE1_SPACING + SPRITE1_SPACING);
    C1(4) <= unsigned(X1_position(9 downto 0)) + (SPRITE1_SPACING + SPRITE1_SPACING + SPRITE1_SPACING + SPRITE1_SPACING);

    -- sprite2 single
    R2 <= unsigned(Y2_position(9 downto 0));
    C2 <= unsigned(X2_position(9 downto 0));

    -- sprite3 single
    R3 <= unsigned(Y3_position(9 downto 0));
    C3 <= unsigned(X3_position(9 downto 0));

    -- sprite4 duplicated 5 times from base X4/Y4
    R4(0) <= unsigned(Y4_position(9 downto 0));
    R4(1) <= unsigned(Y4_position(9 downto 0));
    R4(2) <= unsigned(Y4_position(9 downto 0));
    R4(3) <= unsigned(Y4_position(9 downto 0));
    R4(4) <= unsigned(Y4_position(9 downto 0));

    C4(0) <= unsigned(X4_position(9 downto 0));
    C4(1) <= unsigned(X4_position(9 downto 0)) + SPRITE4_SPACING;
    C4(2) <= unsigned(X4_position(9 downto 0)) + (SPRITE4_SPACING + SPRITE4_SPACING);
    C4(3) <= unsigned(X4_position(9 downto 0)) + SPRITE4_SPACING + SPRITE4_SPACING + SPRITE4_SPACING;
    C4(4) <= unsigned(X4_position(9 downto 0)) + SPRITE4_SPACING + SPRITE4_SPACING + SPRITE4_SPACING + SPRITE4_SPACING;


    -- sprite5 single
    R5 <= unsigned(Y5_position(9 downto 0));
    C5 <= unsigned(X5_position(9 downto 0));
    
        -- sprite6 = title screen
    R6 <= unsigned(Y6_position(9 downto 0));
    C6 <= unsigned(X6_position(9 downto 0));

    -- sprite7 = game over
    R7 <= unsigned(Y7_position(9 downto 0));
    C7 <= unsigned(X7_position(9 downto 0));

    -- sprite8 = win
    R8 <= unsigned(Y8_position(9 downto 0));
    C8 <= unsigned(X8_position(9 downto 0));

    ----------------------------------------------------------------
    -- RGB output priority
    -- player laser > alien laser > shooter > octopus row > alien row > background
    -- with per-alien enable masks
    ----------------------------------------------------------------
process(
    vidon,
    spriteon1, spriteon2, spriteon3, spriteon4, spriteon5, spriteon6, spriteon7, spriteon8,
    M1_raw, M1, M2, M3, M4, M5, M6, M7, M8,
    Background,
    ALIEN1_ENABLE, ALIEN4_ENABLE,
    TITLE_ENABLE, GAMEOVER_ENABLE, WIN_ENABLE
)
begin
    if vidon = '0' then
        rgb_next <= (others => '0');

    elsif (TITLE_ENABLE(0) = '1') and (spriteon6 = '1') then
        rgb_next <= M6;

    elsif (GAMEOVER_ENABLE(0) = '1') and (spriteon7 = '1') then
        rgb_next <= M7;

    elsif (WIN_ENABLE(0) = '1') and (spriteon8 = '1') then
        rgb_next <= M8;

    elsif (spriteon3 = '1') and (not is_whiteish_pixel(M3)) then
        rgb_next <= M3;

    elsif (spriteon5 = '1') and (not is_blackish_pixel(M5)) then
        rgb_next <= M5;

    elsif (spriteon2 = '1') and (not is_blackish_pixel(M2)) then
        rgb_next <= M2;

    elsif (ALIEN4_ENABLE(0) = '1') and (spriteon4(0) = '1') and (not is_blackish_pixel(M4(0))) then
        rgb_next <= M4(0);

    elsif (ALIEN4_ENABLE(1) = '1') and (spriteon4(1) = '1') and (not is_blackish_pixel(M4(1))) then
        rgb_next <= M4(1);

    elsif (ALIEN4_ENABLE(2) = '1') and (spriteon4(2) = '1') and (not is_blackish_pixel(M4(2))) then
        rgb_next <= M4(2);

    elsif (ALIEN4_ENABLE(3) = '1') and (spriteon4(3) = '1') and (not is_blackish_pixel(M4(3))) then
        rgb_next <= M4(3);

    elsif (ALIEN4_ENABLE(4) = '1') and (spriteon4(4) = '1') and (not is_blackish_pixel(M4(4))) then
        rgb_next <= M4(4);

    elsif (ALIEN1_ENABLE(0) = '1') and (spriteon1(0) = '1') and (not is_alien_bg_raw(M1_raw(0))) then
        rgb_next <= M1(0);

    elsif (ALIEN1_ENABLE(1) = '1') and (spriteon1(1) = '1') and (not is_alien_bg_raw(M1_raw(1))) then
        rgb_next <= M1(1);

    elsif (ALIEN1_ENABLE(2) = '1') and (spriteon1(2) = '1') and (not is_alien_bg_raw(M1_raw(2))) then
        rgb_next <= M1(2);

    elsif (ALIEN1_ENABLE(3) = '1') and (spriteon1(3) = '1') and (not is_alien_bg_raw(M1_raw(3))) then
        rgb_next <= M1(3);

    elsif (ALIEN1_ENABLE(4) = '1') and (spriteon1(4) = '1') and (not is_alien_bg_raw(M1_raw(4))) then
        rgb_next <= M1(4);

    else
        rgb_next <= Background(11 downto 0);
    end if;
end process;

-- =========================
-- PIPELINE
-- =========================
process(clk_vga)
begin
    if rising_edge(clk_vga) then
        rgb_reg <= rgb_next;
    end if;
end process;

-- =========================
-- SORTIE VGA
-- =========================
VGA_R <= rgb_reg(11 downto 8);
VGA_G <= rgb_reg(7 downto 4);
VGA_B <= rgb_reg(3 downto 0);

    ----------------------------------------------------------------
    -- AHB register process
    ----------------------------------------------------------------
    process (HCLK, HRESETn)
    begin
        if HRESETn = '0' then
            SlaveOut.HREADYOUT <= '1';
            SlaveOut.HRESP     <= '0';
            SlaveOut.HRDATA    <= (others => '0');

            lastwr   <= '0';
            lastaddr <= (others => '0');

            Background  <= (others => '0');
            X1_position <= (others => '0');
            Y1_position <= (others => '0');

            X2_position <= INIT_X2;
            Y2_position <= INIT_Y2;

            X3_position <= INIT_X3;
            Y3_position <= INIT_Y3;

            X4_position <= INIT_X4;
            Y4_position <= INIT_Y4;

            X5_position <= INIT_X5;
            Y5_position <= INIT_Y5;

            ALIEN1_ENABLE <= x"0000001F";
            ALIEN4_ENABLE <= x"0000001F";
            
            X6_position <= INIT_X6;
            Y6_position <= INIT_Y6;
            X7_position <= INIT_X7;
            Y7_position <= INIT_Y7;
            X8_position <= INIT_X8;
            Y8_position <= INIT_Y8;

            TITLE_ENABLE    <= x"00000001";
            GAMEOVER_ENABLE <= x"00000000";
            WIN_ENABLE      <= x"00000000";

        elsif rising_edge(HCLK) then
            SlaveOut.HREADYOUT <= not invalid;
            SlaveOut.HRESP     <= invalid or not SlaveOut.HREADYOUT;

            if SlaveOut.HRESP = '0' and lastwr = '1' then
                case lastaddr is
                    when x"00" => Background  <= SlaveIn.HWDATA;
                    when x"01" => X1_position <= SlaveIn.HWDATA;
                    when x"02" => Y1_position <= SlaveIn.HWDATA;
                    when x"03" => X2_position <= SlaveIn.HWDATA;
                    when x"04" => Y2_position <= SlaveIn.HWDATA;
                    when x"05" => X3_position <= SlaveIn.HWDATA;
                    when x"06" => Y3_position <= SlaveIn.HWDATA;
                    when x"07" => X4_position <= SlaveIn.HWDATA;
                    when x"08" => Y4_position <= SlaveIn.HWDATA;
                    when x"09" => X5_position <= SlaveIn.HWDATA;
                    when x"0A" => Y5_position <= SlaveIn.HWDATA;
                    when x"0B" => ALIEN1_ENABLE <= SlaveIn.HWDATA;
                    when x"0C" => ALIEN4_ENABLE <= SlaveIn.HWDATA;
                    when x"0D" => X6_position      <= SlaveIn.HWDATA;
                    when x"0E" => Y6_position      <= SlaveIn.HWDATA;
                    when x"0F" => X7_position      <= SlaveIn.HWDATA;
                    when x"10" => Y7_position      <= SlaveIn.HWDATA;
                    when x"11" => X8_position      <= SlaveIn.HWDATA;
                    when x"12" => Y8_position      <= SlaveIn.HWDATA;
                    when x"13" => TITLE_ENABLE     <= SlaveIn.HWDATA;
                    when x"14" => GAMEOVER_ENABLE  <= SlaveIn.HWDATA;
                    when x"15" => WIN_ENABLE       <= SlaveIn.HWDATA;
                    when others => null;
                end case;
            end if;

            if transfer = '1' and invalid = '0' then
                if SlaveIn.HWRITE = '0' then
                    SlaveOut.HRDATA <= (others => '0');
                    case address is
                        when x"00" => SlaveOut.HRDATA <= Background;
                        when x"01" => SlaveOut.HRDATA <= X1_position;
                        when x"02" => SlaveOut.HRDATA <= Y1_position;
                        when x"03" => SlaveOut.HRDATA <= X2_position;
                        when x"04" => SlaveOut.HRDATA <= Y2_position;
                        when x"05" => SlaveOut.HRDATA <= X3_position;
                        when x"06" => SlaveOut.HRDATA <= Y3_position;
                        when x"07" => SlaveOut.HRDATA <= X4_position;
                        when x"08" => SlaveOut.HRDATA <= Y4_position;
                        when x"09" => SlaveOut.HRDATA <= X5_position;
                        when x"0A" => SlaveOut.HRDATA <= Y5_position;
                        when x"0B" => SlaveOut.HRDATA <= ALIEN1_ENABLE;
                        when x"0C" => SlaveOut.HRDATA <= ALIEN4_ENABLE;
                        when x"0D" => SlaveOut.HRDATA <= X6_position;
                        when x"0E" => SlaveOut.HRDATA <= Y6_position;
                        when x"0F" => SlaveOut.HRDATA <= X7_position;
                        when x"10" => SlaveOut.HRDATA <= Y7_position;
                        when x"11" => SlaveOut.HRDATA <= X8_position;
                        when x"12" => SlaveOut.HRDATA <= Y8_position;
                        when x"13" => SlaveOut.HRDATA <= TITLE_ENABLE;
                        when x"14" => SlaveOut.HRDATA <= GAMEOVER_ENABLE;
                        when x"15" => SlaveOut.HRDATA <= WIN_ENABLE;
                        when others => null;
                    end case;
                end if;

                lastaddr <= address;
                lastwr   <= SlaveIn.HWRITE;
            else
                lastwr <= '0';
            end if;
        end if;
    end process;

end arch;
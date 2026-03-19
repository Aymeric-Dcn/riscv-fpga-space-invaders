----------------------------------------------------------------
-- Peripheral Example
-- Theo Soriano
-- Update: 15-05-23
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

	VGA_R	    : out std_logic_vector(3 downto 0);
	VGA_G	    : out std_logic_vector(3 downto 0);
	VGA_B	    : out std_logic_vector(3 downto 0);

	HS			: out std_logic;
	VS			: out std_logic;

	-- AHB-Lite interface
	AHBLITE_IN  : in  AHBLite_master_vector;
	AHBLITE_OUT : out AHBLite_slave_vector);
end;

----------------------------------------------------------------
architecture arch of ahblite_vga is
	signal transfer : std_logic;
	signal invalid  : std_logic;
	signal SlaveIn  : AHBLite_master;
	signal SlaveOut : AHBLite_slave;

	signal address  : std_logic_vector(9 downto 2);
	signal lastaddr : std_logic_vector(9 downto 2);
	signal lastwr   : std_logic;

    -- Memory organization:
    -- +--------+--------------+
    -- | OFFSET | NAME         |
    -- +--------+--------------+
    -- |  x000  | Background   |
    -- |  x004  | X1_position  |
    -- |  x008  | Y1_position  |

	signal Background    : std_logic_vector(31 downto 0);
	signal X1_position   : std_logic_vector(31 downto 0);
	signal Y1_position   : std_logic_vector(31 downto 0);
----------------------------------------------------------------
    
    component VGA_Basic_ROM
        Port ( vidon : in STD_LOGIC;
               hc : in STD_LOGIC_VECTOR (9 downto 0);
               vc : in STD_LOGIC_VECTOR (9 downto 0);
               R1 : in unsigned(9 downto 0);
               C1 : in unsigned(9 downto 0);
               rom_addr4: out std_logic_vector(15 DOWNTO 0);
               spriteon: out STD_LOGIC);
    end component;

	component VGA_640_x_480 is
		Port ( 
			rst 	: in  STD_LOGIC;
			clk 	: in  STD_LOGIC;
			hsync 	: out  STD_LOGIC;
			vsync 	: out  STD_LOGIC;
			hc 		: out  STD_LOGIC_VECTOR (9 downto 0);
			vc 		: out  STD_LOGIC_VECTOR (9 downto 0);
			vidon 	: out  STD_LOGIC);
	end component;
	
	component VGA_Clock is
       Port (
			reset:   in  STD_LOGIC;
			mclk : in  STD_LOGIC;
			clk25 : out  STD_LOGIC;
			clk100 : out STD_LOGIC);
	end component;
	
	component prom_sprite
        Port(
            clka : IN STD_LOGIC;
            addra : IN STD_LOGIC_VECTOR(15 DOWNTO 0);
            douta : OUT STD_LOGIC_VECTOR(11 DOWNTO 0)
        );
    end component;

	signal RST, clk_vga, clk100	        : std_logic;
	signal hsync, vsync					: std_logic;
	signal hc, vc						: std_logic_vector (9 downto 0);
	signal vidon						: std_logic;
	signal R1, C1                       : unsigned(9 downto 0);
	signal M                            :  STD_LOGIC_VECTOR (11 downto 0);
    signal addr                         : STD_LOGIC_VECTOR (15 DOWNTO 0);
    signal spriteon                     : STD_LOGIC;

begin

	AHBLITE_OUT <= to_vector(SlaveOut);
	SlaveIn <= to_record(AHBLITE_IN);

	transfer <= HSEL and SlaveIn.HTRANS(1) and HREADY;
	-- Invalid if not a 32-bit aligned transfer
	invalid  <= transfer and (SlaveIn.HSIZE(2) or (not SlaveIn.HSIZE(1)) or SlaveIn.HSIZE(0) or SlaveIn.HADDR(1) or SlaveIn.HADDR(0));

	address <= SlaveIn.HADDR(address'range);

	U_CLOCK : VGA_Clock
		Port map(
				reset 	=> RST,
				mclk 	=> HCLK,
				clk25 	=> clk_vga,
				clk100 	=> clk100
		);

	U_VGA_640_x_480: VGA_640_x_480
    	Port map( 
		   rst => RST,
           clk => clk_vga,
           hsync => HS,
           vsync => VS,
           hc => hc,
           vc => vc,
           vidon => vidon
		   );
		   
    U_VGA_BASIC_ROM : VGA_Basic_ROM 
        port map (
            vidon => vidon, 
            hc => hc, 
            vc => vc, 
            R1 => R1, 
            C1 => C1, 
            rom_addr4 => addr, 
            spriteon => spriteon
        );
        
    U_prom_sprite : prom_sprite 
    port map (
        clka => clk100, 
        addra => addr, 
        douta => M
    );
	
	RST <= not HRESETn;
	
    R1 <= unsigned(X1_position(9 downto 0));
    C1 <= unsigned(Y1_position(9 downto 0));

    process(vidon, spriteon, M)
    begin
        if vidon = '0' then
            VGA_R <= (others => '0');
            VGA_G <= (others => '0');
            VGA_B <= (others => '0');
        elsif vidon = '1' and spriteon = '1' then
            VGA_R <= M(11 downto 8);
            VGA_G <= M(7 downto 4);
            VGA_B <= M(3 downto 0);
        else
            VGA_R <= Background(11 downto 8);
            VGA_G <= Background(7 downto 4);
            VGA_B <= Background(3 downto 0);
        end if;
    end process;
	
	----------------------------------------------------------------
	
	process (HCLK, HRESETn) begin
		if HRESETn = '0' then
			-- Reset
			SlaveOut.HREADYOUT <= '1';
			SlaveOut.HRESP <= '0';
			SlaveOut.HRDATA <= (others => '0');

			lastwr <= '0';
			lastaddr <= (others => '0');

			-- Reset values
			Background <= (others => '0');

		--------------------------------
		elsif rising_edge(HCLK) then
			-- Error management
			SlaveOut.HREADYOUT <= not invalid;
			SlaveOut.HRESP <= invalid or not SlaveOut.HREADYOUT;

			-- Performe write if requested last cycle and no error occured
        if SlaveOut.HRESP = '0' and lastwr = '1' then
            case lastaddr is
                when x"00" => Background   <= SlaveIn.HWDATA;
                when x"01" => X1_position  <= SlaveIn.HWDATA;
                when x"02" => Y1_position  <= SlaveIn.HWDATA;
                when others =>
            end case;
        end if;

			-- Check for transfer
			if transfer = '1' and invalid = '0' then
				-- Read operation: retrieve data and fill empty spaces with '0'
				if SlaveIn.HWRITE = '0' then
					SlaveOut.HRDATA <= (others => '0');
                    case address is
                        when x"00" => SlaveOut.HRDATA <= Background;
                        when x"01" => SlaveOut.HRDATA <= X1_position;
                        when x"02" => SlaveOut.HRDATA <= Y1_position;
                        when others =>
                    end case;
				end if;

				-- Keep address and write command for next cycle
				lastaddr <= address;
				lastwr <= SlaveIn.HWRITE;
			else
				lastwr <= '0';
			end if;
		end if;
	end process;
end;

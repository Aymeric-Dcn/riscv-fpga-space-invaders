# Space Invaders on a RISC-V microcontroller in an FPGA

[![CI](https://github.com/Aymeric-Dcn/riscv-fpga-space-invaders/actions/workflows/ci.yml/badge.svg)](https://github.com/Aymeric-Dcn/riscv-fpga-space-invaders/actions/workflows/ci.yml)

A complete Space Invaders game running on a **Basys 3 FPGA board** (Xilinx Artix-7): a 32-bit
**RISC-V** core (Ibex, RV32IMC, 50 MHz) runs the game in C, and a **VGA peripheral I designed in VHDL**
draws 16 sprites at 640×480 in real time. Built on ICOBS light, the teaching microcontroller of LIRMM,
during my embedded systems course at Polytech Montpellier.

<p align="center">
  <img src="docs/img/basys3_space_invaders.jpg" width="60%" alt="The game running on a Basys 3, displayed on a VGA monitor">
</p>
<p align="center"><sub>Running on the Basys 3 in the lab at Polytech Montpellier.</sub></p>

<p align="center">
  <img src="docs/img/screen_title.png" width="32%" alt="Title screen">
  <img src="docs/img/screen_gameplay.png" width="32%" alt="Gameplay">
  <img src="docs/img/screen_game_over.png" width="32%" alt="Game over screen">
</p>
<p align="center"><sub>Frames recorded from the VGA outputs of the VHDL peripheral simulated with GHDL, after the
same register writes as the C program (see <a href="#verification">Verification</a>).</sub></p>

## How it works

The work is split the way it is on a real console: the hardware draws, the software decides.

```mermaid
flowchart LR
    subgraph FPGA["Basys 3 — Artix-7 XC7A35T"]
        CPU["Ibex RISC-V core<br/>RV32IMC, 50 MHz<br/>runs main.c"] --> BUS["AHB-Lite bus"]
        BUS --> GPIO["GPIO<br/>buttons, switches"]
        BUS --> TIMER["Timer<br/>10 ms game tick"]
        BUS --> UART["UART<br/>bootloader"]
        BUS --> SEG["7-segment peripheral<br/>0x1102_2000 — score"]
        BUS --> VGA["VGA peripheral<br/>0x1102_4000"]
        subgraph VGA_IN["inside the VGA peripheral"]
            REGS["22 registers<br/>positions, enables"] --> MIX["16 sprite engines<br/>+ priority mux"]
            ROMS["sprite block ROMs<br/>RGB332"] --> MIX
            SYNC["640×480 timing<br/>25 MHz pixel clock"] --> MIX
        end
        VGA --- VGA_IN
    end
    MIX --> SCREEN["VGA monitor<br/>RGB444, HS, VS"]
```

**Software (C)**: every 10 ms the program reads the buttons, moves the shooter, moves the two alien
rows, fires, checks collisions with rectangle tests, updates the score, then writes the new positions
into the VGA registers. It never touches a pixel.

**Hardware (VHDL)**: for every pixel, each sprite engine checks whether the beam is inside its sprite,
reads the colour from its ROM and applies its transparency rule; a fixed priority picks the layer to
show. The image is always stable, whatever the processor is doing.

## The VGA peripheral

`ICOBS_light/RTL/AHBLITE/ahblite_vga.vhd`, memory-mapped at `0x1102_4000`:

| Offset | Register | Use |
|---|---|---|
| `0x00` | `BACKGROUND` | background colour (RGB444) |
| `0x04` / `0x08` | `X1` / `Y1` | alien row: position of the first alien, the four others follow every 110 px |
| `0x0C` / `0x10` | `X2` / `Y2` | shooter |
| `0x14` / `0x18` | `X3` / `Y3` | player laser |
| `0x1C` / `0x20` | `X4` / `Y4` | octopus row |
| `0x24` / `0x28` | `X5` / `Y5` | alien laser |
| `0x2C` / `0x30` | `ALIEN1_ENABLE` / `ALIEN4_ENABLE` | 5-bit masks: one bit per alien, cleared when it is shot |
| `0x34` … `0x48` | `X6` … `Y8` | positions of the three overlay screens |
| `0x4C` / `0x50` / `0x54` | `TITLE_ENABLE` / `GAMEOVER_ENABLE` / `WIN_ENABLE` | overlay screens |

In C the peripheral is a struct at a fixed address (`sw/lib/arch/arch_vga.h`):

```c
VGA.X1 = alien1_base_x;                 // move the whole alien row
VGA.ALIEN1_ENABLE &= ~(1u << i);        // alien i was hit: stop drawing it
```

### Design choices

- **One position per row.** A row of five aliens is five sprite engines sharing one X/Y register pair
  plus a fixed spacing, so the C code moves a whole row with two writes.
- **Fitting in 50 block RAM tiles.** The first version stored sprites in 12-bit colour and needed more
  block RAM than the XC7A35T has (up to 106 % of it during development). The sprites are now stored in
  8-bit RGB332 and expanded to RGB444 in hardware, small images are scaled ×2 to ×5 by
  `VGA_Basic_ROM` instead of being stored large, and ROMs are shared where possible.
- **Transparency without an alpha channel.** Each sprite has a rule: a key colour (`0x4D` for the green
  aliens), near-black pixels or near-white pixels are not drawn, so sprites overlap cleanly.
- **Fixed priority**: overlay screens > player laser > alien laser > shooter > octopus row > alien row >
  background.
- **Timing**: the RGB output is registered on the 25 MHz pixel clock, which removed the negative slack
  that appeared once all the sprite engines were in place.

## Verification

Every push runs the VHDL testbenches with [GHDL](https://github.com/ghdl/ghdl) and builds the game with a
RISC-V GCC on GitHub Actions. Vivado itself cannot run there (installer size and licence), so the
bitstream is still built by hand; everything else is checked automatically.

| Testbench | What it checks |
|---|---|
| all 35 VHDL files | analysed by GHDL (syntax, types, libraries) |
| `tb_vga_640_x_480` | a full frame: 800 pixels per line, 521 lines, hsync low for 96 pixels, vsync low for 2 lines, exactly 640 × 480 visible pixels |
| `tb_vga_basic_rom` | one sprite engine, for all 416,800 pixel positions: `spriteon` high exactly on the sprite, ROM address correct with the ×2 scaling |
| `tb_hex7seg` | the 16 segment patterns of the 7-segment decoder |
| `tb_ahblite_vga` | the **whole VGA peripheral**: registers written over AHB-Lite like `main.c` does, one frame recorded from the `VGA_R/G/B` outputs, for the title, gameplay and game over scenes |

The Xilinx ROM and clock IPs are replaced in simulation by small models that read the same `.coe` sprite
files (`sim/models/`). The three simulated frames are then compared with frames composed independently in
Python from the ROM data (`tools/coe_tools.py check`): they match **pixel for pixel**, and the photo of the
board above shows the same picture.

<p align="center">
  <img src="docs/img/wave_vga_line.png" width="90%" alt="One VGA line in simulation: hsync, vidon and the horizontal counter">
</p>
<p align="center">
  <img src="docs/img/wave_sprite_line.png" width="90%" alt="A sprite engine crossing an alien: spriteon and the ROM address">
</p>

Run it locally with GHDL 5 (`sim/run.sh --quick` skips the three full frames, about 90 s each):

```bash
sim/run.sh
python tools/coe_tools.py check sim/out      # needs pillow
python tools/plot_waves.py sim/out docs/img  # needs matplotlib
```

## The game

| Control | Action |
|---|---|
| any button | start, or restart after a win or a game over |
| left / right buttons | move the shooter (it fires automatically) |
| 3 right-hand switches | difficulty, read at start: easy, medium, hard, hardcore, impossible |

Two rows of five aliens move in turn and step down at each edge; the alien closest to the shooter fires.
Each alien is worth 100 points, shown on the 7-segment display. The difficulty sets the alien speed,
the fire rates and the shooter's hit points. The game is lost when the shooter runs out of hit points
or when an alien reaches the shooter or the bottom of the screen.

## Build and run

Requirements: Vivado (the ICOBS light scripts target 2020.2), a Basys 3 board, the RISC-V GCC toolchain
(`sw/install_riscv_toolchain.sh`).

```bash
# 1. Generate the Vivado project, then open ICOBS_light_PROJECT_DIR/ICOBS_light_PROJECT_DIR.xpr
#    and generate the bitstream
vivado -mode batch -source generate_ICOBS_light_PROJECT.tcl

# 2. Build the game
cd sw && make          # output/demo-icobs-light.hex
```

With a recent GCC (12 or later), add `GFLAGS="-march=rv32imc_zicsr -mabi=ilp32"`; the CI shows a complete
command with the xPack `riscv-none-elf` toolchain.

3. Program the board with the bitstream; it contains the bootloader.
4. Send `sw/output/demo-icobs-light.hex` over the USB-UART with the ICOBS code loader.
   The game starts on the title screen.

The [release](../../releases) has the bitstream and the compiled game, to try it without building.

> The bitstream and the game in the release are the ones built and demonstrated at the end of the course.
> The additions to `generate_ICOBS_light_PROJECT.tcl` were written afterwards and have not been run in Vivado yet.

## Repository layout

```
ICOBS_light/
  RTL/AHBLITE/ahblite_vga.vhd     the VGA game peripheral
  RTL/AHBLITE/ahblite_my_periph.vhd  the 7-segment peripheral
  RTL/7SEG/                       7-segment controller (lab 1)
  RTL/VGA_640_x_480.vhd           VGA timing
  RTL/VGA_Basic_ROM.vhd           sprite engine: pixel → ROM address, inside/outside, scaling
  COE/sprites/                    sprite images (RGB332)
  IP/                             block ROMs and VGA pixel clock
  FPGA/Basys3-Master.xdc          pin constraints
  RTL/IBEX, RTL/OBI, RTL/MCU …     ICOBS light platform (LIRMM) and Ibex core (lowRISC)
sim/tb/                           VHDL testbenches
sim/models/                       simulation models of the Xilinx ROM and clock IPs
sw/src/main.c                     the game
sw/lib/arch/arch_vga.h            VGA register map
tools/coe_tools.py                .coe sprites → PNG, reference frames, frame check
tools/plot_waves.py               waveform images from the simulation
docs/img/                         photo, simulated frames, waveforms, sprites
```

## Development log

The history of this repository was rebuilt from the project archives I kept (one snapshot per
milestone, dated from the files); the dates below come from my lab reports and my working notes.

| When | Step |
|---|---|
| Sep 2025 | Lab 1: 7-segment display driver in VHDL, testbench, post-implementation timing |
| Autumn 2025 | VGA 640×480 timing generator; an image in block ROM; a sprite bouncing around the screen |
| Dec 2025 – Feb 2026 | ICOBS light: reading the RISC-V assembly of a C program (CPI 1.64, about 30 MIPS at 50 MHz), UART bootloader, first custom AHB-Lite peripheral driving the 7-segment display from C |
| 16–19 Mar 2026 | VGA peripheral on the bus: background colour register, then a sprite in block ROM |
| 23 Mar | Sprite moved by software (screensaver), second sprite |
| 25–27 Mar | Transparency, five aliens per row, shooter and lasers, collisions, score, difficulty levels |
| 30 Mar | Title, game over and win screens; timing fixed by registering the RGB output |
| 31 Mar – 1 Apr | Block RAM budget: 8-bit sprites, scaling, shared ROMs |
| 2 Apr 2026 | Final alien movement (rows moving in turn) |

## Credits and licence

ICOBS light was developed at LIRMM (Univ. Montpellier, CNRS) by Theo Soriano and Guillaume Patrigeon;
the RISC-V core is [Ibex](https://github.com/lowRISC/ibex) by lowRISC (Apache 2.0). My own files are
under the MIT licence; [NOTICE.md](NOTICE.md) lists who wrote what.

**Aymeric Duchene**, Electronics and Embedded Systems engineering student at Polytech Montpellier.
[GitHub](https://github.com/Aymeric-Dcn)

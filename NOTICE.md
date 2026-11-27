# Authors and third-party code

## Written for this project (Aymeric Duchene, MIT licence)

- `ICOBS_light/RTL/7SEG/`: 7-segment display controller
- `ICOBS_light/RTL/AHBLITE/ahblite_vga.vhd`: VGA game peripheral (started from the ICOBS peripheral template)
- `ICOBS_light/RTL/AHBLITE/ahblite_my_periph.vhd`: 7-segment peripheral (started from the ICOBS peripheral template)
- `ICOBS_light/RTL/VGA_640_x_480.vhd`, `ICOBS_light/RTL/VGA_Basic_ROM.vhd`: VGA timing and sprite addressing
- `ICOBS_light/COE/sprites/`, `ICOBS_light/IP/prom_*`, `ICOBS_light/IP/VGA_Clock`: sprite ROMs and pixel clock
- `sw/src/main.c`, `sw/lib/arch/arch_vga.h`, `sw/lib/arch/arch_my_periph.h`: the game and the register maps
- The integration changes in `constants.vhd`, `ahb_decoder_mcu.vhd`, `mcu_peripherals.vhd`, `top_mcu.vhd`,
  `ICOBS_light_TOP.vhd`, `Basys3-Master.xdc`, `generate_ICOBS_light_PROJECT.tcl` and `sw/lib/arch/arch.h`
- `tools/`, `docs/img/`

## ICOBS light (LIRMM)

The rest of `ICOBS_light/` (processor wrapper, OBI interconnect, AHB-Lite peripherals, bootloader),
`generate_ICOBS_light_PROJECT.tcl` and the software template in `sw/` (startup code, linker script, drivers,
documentation) come from **ICOBS light**, developed at LIRMM (Univ. Montpellier, CNRS) by Theo Soriano and
Guillaume Patrigeon and used in the embedded systems course at Polytech Montpellier. These files keep their
original authors and are not covered by this repository's MIT licence. Original README: `docs/ICOBS_light_README.md`.

## Ibex (lowRISC)

`ICOBS_light/RTL/IBEX/IBEX_CORE` and `ICOBS_light/RTL/IBEX/SHARED` are from the
[Ibex RISC-V core](https://github.com/lowRISC/ibex), © lowRISC contributors, Apache License 2.0.

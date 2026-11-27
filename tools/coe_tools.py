#!/usr/bin/env python3
"""
Read the sprite .coe files of the VGA peripheral and turn them into PNG images.

    python tools/coe_tools.py sprites            # one PNG per sprite in docs/img/sprites/
    python tools/coe_tools.py scenes             # title, gameplay and game over frames in docs/img/
    python tools/coe_tools.py check DIR          # compare the frames simulated by sim/run.sh with the scenes

Colours are decoded the way ahblite_vga.vhd does it: 8-bit RGB332 expanded to RGB444
(R2 R1 R0 R2 | G2 G1 G0 G2 | B1 B0 B1 B0), or 12-bit RGB444 as is.
The reference scenes are composed in Python from the ROM data, the scales, the transparency rules
and the positions used by the hardware and by sw/src/main.c. `check` compares them with the frames
recorded from the simulated VHDL peripheral (sim/tb/tb_ahblite_vga.vhd).
"""

import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SPRITES = ROOT / "ICOBS_light" / "COE" / "sprites"
OUT = ROOT / "docs" / "img"


def read_coe(path: Path):
    """Return (width, height, bits, values) from a .coe file written by the image converter."""
    text = path.read_text(encoding="utf-8", errors="replace")
    header = re.search(r"Height:\s*(\d+),\s*Width:\s*(\d+),\s*Bits:\s*(\d+)", text)
    body = text.split("memory_initialization_vector=", 1)[1]
    values = [int(v, 16) for v in re.findall(r"[0-9A-Fa-f]+", body.split(";")[0])]
    if header:
        h, w, bits = (int(g) for g in header.groups())
    else:  # early 12-bit files have no header
        w, h, bits = 240, 160, 12
    assert len(values) >= w * h, f"{path.name}: {len(values)} values for {w}x{h}"
    return w, h, bits, values[: w * h]


def to_rgb444(value: int, bits: int) -> int:
    if bits == 12:
        return value
    r, g, b = (value >> 5) & 7, (value >> 2) & 7, value & 3
    return ((r << 1 | r >> 2) << 8) | ((g << 1 | g >> 2) << 4) | (b << 2 | b)


def rgb888(pix444: int):
    return tuple(((pix444 >> s) & 0xF) * 17 for s in (8, 4, 0))


def sprite_image(path: Path, scale: int = 1) -> Image.Image:
    w, h, bits, values = read_coe(path)
    img = Image.new("RGB", (w, h))
    img.putdata([rgb888(to_rgb444(v, bits)) for v in values])
    return img.resize((w * scale, h * scale), Image.NEAREST)


# ---------------------------------------------------------------- scenes
# name: (coe file, scale, transparency rule) as in ahblite_vga.vhd
LAYERS = {
    "alien":   ("spaceinv1.coe", 2, "key4D"),
    "octopus": ("octopus.coe", 2, "black"),
    "shooter": ("sprite_shooter.coe", 1, "black"),
    "title":   ("title.coe", 5, None),
    "gameover": ("game_over.coe", 4, None),
    "win":     ("win.coe", 4, None),
}
SPACING = 110


def transparent(raw: int, pix: int, rule) -> bool:
    if rule == "key4D":
        return raw == 0x4D
    if rule == "black":
        return all(((pix >> s) & 0xF) <= 2 for s in (8, 4, 0))
    return False


def draw(frame: Image.Image, layer: str, x: int, y: int) -> None:
    name, scale, rule = LAYERS[layer]
    w, h, bits, values = read_coe(SPRITES / name)
    px = frame.load()
    for j in range(h * scale):
        for i in range(w * scale):
            raw = values[(j // scale) * w + i // scale]
            pix = to_rgb444(raw, bits)
            if not transparent(raw, pix, rule) and 0 <= x + i < 640 and 0 <= y + j < 480:
                px[x + i, y + j] = rgb888(pix)


def scene_images() -> dict:
    """The three reference frames, composed in Python from the ROM data."""
    # Positions written by reset_game() in sw/src/main.c and the overlay positions of ahblite_vga.vhd
    def gameplay():
        f = Image.new("RGB", (640, 480))
        for k in range(5):
            draw(f, "alien", 40 + k * SPACING, 50)
            draw(f, "octopus", 55 + k * SPACING, 140)
        draw(f, "shooter", 285, 448)
        return f

    title = Image.new("RGB", (640, 480))
    draw(title, "title", 80, 80)
    over = gameplay()
    draw(over, "gameover", 120, 124)
    return {"title": title, "gameplay": gameplay(), "gameover": over}


SCENE_FILES = {"title": "screen_title.png", "gameplay": "screen_gameplay.png", "gameover": "screen_game_over.png"}


def scenes() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, img in scene_images().items():
        img.save(OUT / SCENE_FILES[name])
    print("✓ scenes in", OUT.relative_to(ROOT))


def read_ppm(path: Path) -> Image.Image:
    """Plain PPM (P3) written by sim/tb/tb_ahblite_vga.vhd, 4 bits per channel."""
    tokens = path.read_text().split()
    assert tokens[0] == "P3", f"{path} is not a plain PPM"
    w, h, maxval = (int(t) for t in tokens[1:4])
    values = [int(t) * 255 // maxval for t in tokens[4:4 + 3 * w * h]]
    img = Image.new("RGB", (w, h))
    img.putdata(list(zip(values[0::3], values[1::3], values[2::3])))
    return img


def check(sim_dir: Path) -> int:
    """Pixel-exact comparison between the VHDL simulation and the Python composition."""
    failures = 0
    for name, expected in scene_images().items():
        frame = read_ppm(sim_dir / f"frame_{name}.ppm")
        frame.save(sim_dir / f"frame_{name}.png")
        fb, eb = frame.tobytes(), expected.tobytes()
        diff = sum(fb[i:i + 3] != eb[i:i + 3] for i in range(0, len(fb), 3))
        status = "✓" if diff == 0 else "✗"
        print(f"{status} {name}: {diff} pixels differ out of {640 * 480}")
        failures += diff != 0
    return failures


def sprites() -> None:
    out = OUT / "sprites"
    out.mkdir(parents=True, exist_ok=True)
    for coe in sorted(SPRITES.glob("*.coe")):
        sprite_image(coe, scale=4).save(out / f"{coe.stem}.png")
    print("✓ sprites in", out.relative_to(ROOT))


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "sprites":
        sprites()
    elif command == "scenes":
        scenes()
    elif command == "check" and len(sys.argv) == 3:
        sys.exit(1 if check(Path(sys.argv[2])) else 0)
    elif command == "file" and len(sys.argv) == 4:
        sprite_image(Path(sys.argv[2])).save(sys.argv[3])
    else:
        print(__doc__)

#!/usr/bin/env python3
"""
Draw the README waveforms from the VCD files recorded by sim/run.sh.

    python tools/plot_waves.py sim/out docs/img

vga_line.png   one VGA line from tb_vga_640_x_480: hsync, porches, visible area
sprite_line.png the same line crossing a sprite in tb_vga_basic_rom: spriteon and ROM address
"""

import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import matplotlib.ticker  # noqa: E402,F401

FS_PER_US = 1e9


def read_vcd(path: Path, names):
    """Return {name: [(time_us, int_value), ...]} for top-level signals of the testbench."""
    ids, waves = {}, {n: [] for n in names}
    time = 0.0
    with path.open() as f:
        for line in f:
            parts = line.split()
            if not parts:
                continue
            if parts[0] == "$var":
                # the testbench's own signals come first; later ones with the same name are inside the DUT
                name = parts[4].split("[")[0]
                if name in names and name not in ids.values():
                    ids[parts[3]] = name
            elif parts[0].startswith("#"):
                time = int(parts[0][1:]) / FS_PER_US
            elif parts[0][0] in "01uxzUXZ" and len(parts) == 1 and parts[0][1:] in ids:
                waves[ids[parts[0][1:]]].append((time, 1 if parts[0][0] == "1" else 0))
            elif parts[0].startswith("b") and len(parts) == 2 and parts[1] in ids:
                bits = parts[0][1:]
                value = int(bits, 2) if set(bits) <= {"0", "1"} else None
                waves[ids[parts[1]]].append((time, value))
    return waves


def steps(wave, t_end):
    xs, ys = [], []
    for i, (t, v) in enumerate(wave):
        xs += [t, wave[i + 1][0] if i + 1 < len(wave) else t_end]
        ys += [v, v]
    return xs, ys


def digital(ax, wave, t_end, label, color):
    xs, ys = steps(wave, t_end)
    ax.plot(xs, ys, color=color, lw=1.6)
    ax.set_ylim(-0.3, 1.4)
    ax.set_yticks([])
    ax.set_ylabel(label, rotation=0, ha="right", va="center", fontsize=10, family="monospace")


def style(ax):
    for side in ("top", "right", "left"):
        ax.spines[side].set_visible(False)
    ax.grid(axis="x", color="#e5e5e5", lw=0.6)


def span(ax, t0, t1, y, text, color="#444"):
    ax.annotate("", xy=(t0, y), xytext=(t1, y), arrowprops=dict(arrowstyle="<->", color=color, lw=1))
    ax.text((t0 + t1) / 2, y + 0.12, text, ha="center", va="bottom", fontsize=8.5, color=color)


def vga_line(sim: Path, out: Path):
    w = read_vcd(sim / "vga_line.vcd", ["hsync", "vidon", "hc"])
    px = 0.04  # µs per pixel at 25 MHz
    t_vis = next(t for t, v in w["vidon"] if v == 1)      # first visible pixel of the first visible line
    t0 = t_vis - 144 * px                                  # start of that line (hc = 0)
    t_end = t0 + 800 * px
    fig, axes = plt.subplots(3, 1, figsize=(11, 3.6), sharex=True, gridspec_kw={"height_ratios": [1, 1, 1.4]})
    digital(axes[0], w["hsync"], t_end, "hsync", "#1f6feb")
    span(axes[0], t0, t0 + 96 * px, 0.45, "sync 96 px")
    span(axes[0], t0 + 96 * px, t0 + 144 * px, 0.45, "back porch 48", "#888")
    digital(axes[1], w["vidon"], t_end, "vidon", "#2da44e")
    span(axes[1], t0 + 144 * px, t0 + 784 * px, 0.45, "640 visible pixels = 25.6 µs")
    span(axes[1], t0 + 784 * px, t_end, 0.45, "16", "#888")
    hc = [(t, v) for t, v in w["hc"] if v is not None and t0 - 0.5 <= t <= t_end]
    xs, ys = steps(hc, t_end)
    axes[2].plot(xs, ys, color="#8250df", lw=1.2)
    axes[2].set_ylabel("hc", rotation=0, ha="right", va="center", fontsize=10, family="monospace")
    axes[2].set_yticks([0, 144, 784])
    axes[2].set_xticks([t0 + 4 * k for k in range(9)])
    axes[2].xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda t, _: f"{t - t0:.0f}"))
    axes[2].set_xlim(t0 - 0.5, t_end + 0.5)
    axes[2].set_xlabel("time since the start of the line (µs) — line 31, the first visible one: 800 pixels at 25 MHz = 32 µs; 521 lines = 60 Hz")
    for ax in axes:
        style(ax)
    fig.suptitle("tb_vga_640_x_480: one VGA line (GHDL simulation)", fontsize=11, x=0.01, ha="left")
    fig.tight_layout()
    fig.savefig(out / "wave_vga_line.png", dpi=130)
    plt.close(fig)


def sprite_line(sim: Path, out: Path):
    w = read_vcd(sim / "sprite_line.vcd", ["hc", "spriteon", "addr"])
    on = [t for t, v in w["spriteon"] if v == 1]
    off = [t for t, v in w["spriteon"] if v == 0 and on and t > on[0]]
    t_on, t_off = on[0], off[0]
    a, b = t_on - 1.0, t_off + 1.0
    fig, axes = plt.subplots(3, 1, figsize=(11, 3.6), sharex=True, gridspec_kw={"height_ratios": [1.2, 1, 1.4]})
    hc = [(t, v) for t, v in w["hc"] if v is not None]
    xs, ys = steps(hc, b)
    axes[0].plot(xs, ys, color="#8250df", lw=1.2)
    axes[0].set_ylabel("hc", rotation=0, ha="right", va="center", fontsize=10, family="monospace")
    axes[0].set_yticks([184, 284])
    axes[0].set_ylim(150, 320)
    digital(axes[1], w["spriteon"], b, "spriteon", "#2da44e")
    span(axes[1], t_on, t_off, 0.45, "50 ROM pixels x2 = 100 screen pixels (4 µs)")
    addr = [(t, v) for t, v in w["addr"] if v is not None and a <= t <= b and v < 10000]
    inside = [(t, v) for t, v in addr if t_on <= t < t_off]
    xs, ys = steps(inside, t_off)
    axes[2].plot(xs, ys, color="#cf222e", lw=1.2)
    axes[2].set_ylabel("ROM\naddress", rotation=0, ha="right", va="center", fontsize=10, family="monospace")
    axes[2].set_yticks([inside[0][1], inside[-1][1]])
    axes[2].set_xlim(a, b)
    axes[2].set_xlabel("time (µs) — line 101 of the frame, alien at X = 40, Y = 50: ROM row 10, each address held 2 pixels")
    for ax in axes:
        style(ax)
    fig.suptitle("tb_vga_basic_rom: a sprite engine crossing an alien (GHDL simulation)", fontsize=11, x=0.01, ha="left")
    fig.tight_layout()
    fig.savefig(out / "wave_sprite_line.png", dpi=130)
    plt.close(fig)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sim_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    vga_line(sim_dir, out_dir)
    sprite_line(sim_dir, out_dir)
    print("✓ waveforms in", out_dir)

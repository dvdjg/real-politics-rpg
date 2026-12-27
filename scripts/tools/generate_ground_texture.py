#!/usr/bin/env python3
"""Genera el tile de suelo empedrado sin costuras para la plaza (512x512).

Uso:
  python scripts/tools/generate_ground_texture.py
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics" / "assets" / "textures" / "tex_town_ground_tile_512.png"
SIZE = 512
SEED = 27122026


def draw_wrapped(draw: ImageDraw.ImageDraw, bounds: tuple[int, int, int, int], fill: tuple[int, int, int], radius: int, outline: tuple[int, int, int] | None = None) -> None:
    left, top, right, bottom = bounds
    for dx in (-SIZE, 0, SIZE):
        for dy in (-SIZE, 0, SIZE):
            draw.rounded_rectangle((left + dx, top + dy, right + dx, bottom + dy), radius=radius, fill=fill, outline=outline, width=2 if outline else 0)


def main() -> int:
    rng = random.Random(SEED)
    base = Image.new("RGB", (SIZE, SIZE), (92, 93, 73))
    draw = ImageDraw.Draw(base)
    cell = SIZE // 8
    for row in range(-1, 9):
        offset = (cell // 2) if row % 2 else 0
        for col in range(-1, 9):
            cx = col * cell + offset + cell // 2 + rng.randint(-5, 5)
            cy = row * cell + cell // 2 + rng.randint(-5, 5)
            half_w = cell // 2 - rng.randint(4, 8)
            half_h = cell // 2 - rng.randint(4, 8)
            shade = rng.randint(-18, 18)
            stone = (138 + shade, 136 + shade, 119 + shade)
            dark = (88 + shade // 2, 90 + shade // 2, 78 + shade // 2)
            draw_wrapped(draw, (cx - half_w, cy - half_h, cx + half_w, cy + half_h), stone, 14, dark)
            draw_wrapped(draw, (cx - half_w + 8, cy - half_h + 7, cx + half_w - 14, cy + half_h - 18), (min(255, stone[0] + 17), min(255, stone[1] + 16), min(255, stone[2] + 13)), 12)
    overlay = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
    overlay_draw = ImageDraw.Draw(overlay)
    for _ in range(190):
        x = rng.randint(0, SIZE - 1)
        y = rng.randint(0, SIZE - 1)
        radius = rng.randint(3, 11)
        green = (rng.randint(48, 92), rng.randint(82, 118), rng.randint(35, 58))
        for dx in (-SIZE, 0, SIZE):
            for dy in (-SIZE, 0, SIZE):
                if -radius <= x + dx <= SIZE + radius and -radius <= y + dy <= SIZE + radius:
                    overlay_draw.ellipse((x + dx - radius, y + dy - radius, x + dx + radius, y + dy + radius), fill=green)
    blended = Image.blend(base, overlay, 0.18)
    blended = blended.filter(ImageFilter.GaussianBlur(0.45))
    pixels = blended.load()
    noise_rng = random.Random(SEED + 1)
    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b = pixels[x, y]
            n = noise_rng.randint(-9, 9)
            pixels[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    blended.save(OUTPUT, format="PNG")
    print(f"GROUND_TEXTURE_OK path={OUTPUT.relative_to(ROOT)} size={SIZE}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

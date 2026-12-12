"""Build small deterministic UI textures and optimize the four generated sprites.

Requires the existing development environment's Pillow; no app dependency.
Usage: python tools/build_premium_result_textures.py --sprite-dir <png-directory>
Input names: trophy.png, anchor.png, shield.png, deck.png.
"""
import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


def build(output: Path, sprites: Path | None):
    output.mkdir(parents=True, exist_ok=True)
    rng = random.Random(60714)
    size = 192
    for name, base, amplitude in [
        ("parchment_texture", (247, 230, 190), 9),
        ("navy_wave_texture", (17, 65, 85), 8),
        ("wood_grain", (192, 139, 72), 13),
    ]:
        image = Image.new("RGB", (size, size))
        pixels = image.load()
        for y in range(size):
            for x in range(size):
                grain = rng.gauss(0, amplitude * .38)
                grain += math.sin(x * math.pi / 48) * math.cos(y * math.pi / 96) * amplitude * .3
                if name == "wood_grain":
                    grain += math.sin(y * .62 + math.sin(x * .04) * 3) * 6
                pixels[x, y] = tuple(max(0, min(255, int(c + grain))) for c in base)
        draw = ImageDraw.Draw(image)
        if name == "navy_wave_texture":
            for y in range(-24, size + 24, 24):
                points = [(x, y + int(4 * math.sin(x * math.pi / 24))) for x in range(size)]
                draw.line(points, fill=(31, 87, 103), width=1)
            for x in range(0, size, 4):
                draw.line((x, 0, x, size), fill=(15, 59, 80), width=1)
        if name == "parchment_texture":
            for _ in range(350):
                x, y = rng.randrange(size), rng.randrange(size)
                draw.line((x, y, min(size - 1, x + rng.randrange(2, 8)), y), fill=(225, 202, 157), width=1)
            image = image.filter(ImageFilter.GaussianBlur(.3))
        image.save(output / f"{name}.webp", quality=86, method=6)

    if sprites:
        for name, target, bounds in [
            ("trophy", "gold_trophy", (520, 430)),
            ("anchor", "anchor_medallion", (520, 430)),
            ("shield", "level_shield", (540, 480)),
            ("deck", "ship_deck", (600, 570)),
        ]:
            image = Image.open(sprites / f"{name}.png").convert("RGBA")
            mask = image.getchannel("A").point(lambda a: 255 if a > 10 else 0)
            image = image.crop(mask.getbbox())
            image.thumbnail(bounds, Image.Resampling.LANCZOS)
            image.save(output / f"{target}.webp", quality=86, method=6, alpha_quality=96)
    for file in sorted(output.glob("*.webp")):
        image = Image.open(file)
        print(f"{file.name}: {image.width}x{image.height}, {file.stat().st_size} bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--sprite-dir", type=Path)
    parser.add_argument("--output", type=Path, default=Path("apps/mobile/assets/art/premium_results"))
    args = parser.parse_args()
    build(args.output, args.sprite_dir)

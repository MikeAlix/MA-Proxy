"""Build the README hero image from the MA Proxy brand assets.

Usage (from the repository root):
    python scripts/make_readme_assets.py
Requires Pillow. The generated files live in docs/assets/.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "assets"
OUT.mkdir(parents=True, exist_ok=True)

W, H = 1600, 560


def vertical_gradient(top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(image)
    for y in range(H):
        t = y / (H - 1)
        color = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line((0, y, W, y), fill=color)
    return image


base = vertical_gradient((5, 9, 29), (10, 20, 62)).convert("RGBA")

# Soft blue/cyan/violet light pools behind the wordmark.
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse((440, 70, 1140, 520), fill=(47, 123, 255, 105))
gd.ellipse((880, -140, 1500, 430), fill=(155, 123, 255, 70))
gd.ellipse((-180, 170, 560, 760), fill=(62, 220, 255, 55))
glow = glow.filter(ImageFilter.GaussianBlur(120))
base = Image.alpha_composite(base, glow)

# Thin top/bottom accents.
accent = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ad = ImageDraw.Draw(accent)
ad.rectangle((0, 0, W, 4), fill=(47, 123, 255, 230))
ad.rectangle((0, H - 3, W, H), fill=(62, 220, 255, 150))
base = Image.alpha_composite(base, accent)

icon = Image.open(ROOT / "brandbook" / "assets" / "icon-512.png").convert("RGBA")
icon.thumbnail((330, 330), Image.Resampling.LANCZOS)
base.alpha_composite(icon, (120, 115))

wordmark = Image.open(ROOT / "thin_vpn" / "assets" / "branding" / "wordmark-new-dark.png").convert("RGBA")
wordmark.thumbnail((900, 240), Image.Resampling.LANCZOS)
base.alpha_composite(wordmark, (505, 130))

draw = ImageDraw.Draw(base)
draw.rounded_rectangle((508, 370, 584, 375), radius=2, fill=(62, 220, 255, 255))

try:
    tagline_font = ImageFont.truetype(r"C:\Windows\Fonts\bahnschrift.ttf", 27)
except OSError:
    tagline_font = ImageFont.load_default()

draw.text((508, 393), "VPN-КЛИЕНТ ДЛЯ WINDOWS И ANDROID", font=tagline_font, fill=(198, 211, 255, 255))
draw.text((508, 438), "ПРИВАТНОСТЬ  •  СКОРОСТЬ  •  ПРОСТОТА", font=tagline_font, fill=(126, 146, 198, 255))

base.convert("RGB").save(OUT / "hero.png", optimize=True)
icon.save(OUT / "icon.png", optimize=True)
print(f"Wrote {OUT / 'hero.png'} and {OUT / 'icon.png'}")

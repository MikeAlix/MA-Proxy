"""Build review-only wordmark mockups. Nothing in the app or brandbook is changed.

The proposal (v2, after review):
  * make "roxy" 20 % larger than the original and keep its baseline (r/x) on
    the bottom edge of P;
  * keep the same 52 px header box; the wider roxy extends the native artboard
    to 1972 × 471, so the lockup is about 5.6 % narrower than the current
    header and the whole wordmark is still a little smaller;
  * tuck "MAX ANONIM PROXY" under the baseline, starting at M and ending
    before the y descender (fully matching the user's reference crop).
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(__file__).resolve().parent
BRAND = ROOT / "thin_vpn" / "assets" / "branding"

BAHN = r"C:\Windows\Fonts\bahnschrift.ttf"
SEGOE = r"C:\Windows\Fonts\segoeui.ttf"
SEGOE_BOLD = r"C:\Windows\Fonts\segoeuib.ttf"

NAVY = (12, 21, 48, 255)
LIGHT_BG = (244, 247, 255, 255)
DARK_BG = (5, 9, 29, 255)
WHITE = (255, 255, 255, 255)
INK = (12, 21, 48, 255)
MUTED = (96, 112, 143, 255)
MUTED_DARK = (154, 174, 214, 255)
ACCENT = (36, 102, 240, 255)
CARD_LIGHT = (255, 255, 255, 255)
CARD_DARK = (10, 19, 50, 255)

SRC_W, SRC_H = 1823, 411
ROXY_SCALE = 1.20
# Tight roxy crop in the source (after the 43 px baseline shift: y 164..454).
ROXY_SRC_BOX = (1080, 121, SRC_W, SRC_H)
P_BOTTOM = 371
NEW_W = round(1080 + (SRC_W - 1080) * ROXY_SCALE)
NEW_H = round(P_BOTTOM + (454 - P_BOTTOM) * ROXY_SCALE)
# The small Y ends exactly at the right edge of the big x: in the new artboard
# x ends at 1730 inclusive (1731 px of advance). At 2× header scale that is
# 382 px wide; the y descender starts around x=395, leaving ~13 px of air.
MOTTO_WIDTH_RATIO = 1731 / 1972


def font(path: str, size: int, variation: str | None = None) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(path, size)
    if variation:
        try:
            f.set_variation_by_name(variation)
        except Exception:
            pass
    return f


def load_current(theme: str) -> Image.Image:
    # Keep a frozen 1823 × 411 copy of the pre-1.4.0 source here. Reading the
    # live app asset would re-apply the 1.20× roxy scaling on every rebuild.
    return Image.open(OUT / f"source-wordmark-{theme}.png").convert("RGBA")


def make_proposed_wordmark(theme: str) -> Image.Image:
    src = load_current(theme)
    out = Image.new("RGBA", (NEW_W, NEW_H), (0, 0, 0, 0))
    # MA + P stay put.
    out.alpha_composite(src.crop((0, 0, 1041, SRC_H)), (0, 0))
    # r/o/x/y are 20% larger; their baseline sits on P's bottom.
    roxy = src.crop(ROXY_SRC_BOX).resize(
        (round((SRC_W - 1080) * ROXY_SCALE), round((SRC_H - 121) * ROXY_SCALE)),
        Image.LANCZOS,
    )
    roxy_top = round(P_BOTTOM - (P_BOTTOM - 164) * ROXY_SCALE)
    out.alpha_composite(roxy, (1080, roxy_top))
    return out


def render_motto(text: str, target_width: float, size: float, color: tuple[int, int, int, int]) -> Image.Image:
    """Draw Bahnschrift Bold with per-glyph tracking so ink spans target_width."""
    ss = 4
    px = max(8, round(size * ss))
    f = font(BAHN, px, "Bold")
    chars = list(text)
    advances = [f.getlength(ch) for ch in chars]
    natural = sum(advances)
    target = target_width * ss
    spacing = (target - natural) / max(1, len(chars) - 1)
    w = int(target + px * 3)
    h = int(px * 2.2)

    def draw_with(sp: float):
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        x = 0.0
        for ch, adv in zip(chars, advances):
            d.text((x, px * 1.45), ch, font=f, fill=color, anchor="ls")
            x += adv + sp
        bbox = layer.getchannel("A").getbbox()
        return layer, bbox

    for _ in range(5):
        layer, bbox = draw_with(spacing)
        if bbox is None:
            break
        ink_w = bbox[2] - bbox[0]
        spacing += (target - ink_w) / max(1, len(chars) - 1)
    layer, bbox = draw_with(spacing)
    ink = layer.crop(bbox)
    out_w = max(1, round(target_width))
    out_h = max(1, round(ink.height * out_w / ink.width))
    return ink.resize((out_w, out_h), Image.LANCZOS)


def lockup(
    theme: str,
    proposed: bool,
    box_height: float,
    motto_size: float,
    motto_gap: float,
    *,
    with_guides: bool = False,
) -> Image.Image:
    wm = make_proposed_wordmark(theme) if proposed else load_current(theme)
    native_h = NEW_H if proposed else SRC_H
    w = round(box_height * (NEW_W if proposed else SRC_W) / native_h)
    h = round(box_height)
    wm_small = wm.resize((w, h), Image.LANCZOS)
    motto_color = (169, 184, 220, 255) if theme == "dark" else (107, 120, 148, 255)
    motto_w = round(w * MOTTO_WIDTH_RATIO) if proposed else w
    motto = render_motto("MAX ANONIM PROXY", motto_w, motto_size, motto_color)
    gap = round(motto_gap)
    if proposed:
        # Reference: motto is tucked right under the baseline; it overlaps the
        # y descender's vertical band but stops before the descender itself.
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        canvas.alpha_composite(wm_small, (0, 0))
        canvas.alpha_composite(motto, (0, h - motto.height))
    else:
        canvas = Image.new("RGBA", (w, h + gap + motto.height), (0, 0, 0, 0))
        canvas.alpha_composite(wm_small, (0, 0))
        canvas.alpha_composite(motto, (0, h + gap))
    if with_guides:
        # Draw dashed guides into a separate overlay so the artwork itself is untouched.
        overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(overlay)
        if proposed:
            p_bottom = round(371 * h / native_h)
            guide_y = p_bottom
        else:
            guide_y = round(371 * h / native_h)
        for x in range(0, w, 14):
            d.line([(x, guide_y), (min(x + 7, w - 1), guide_y)], fill=(255, 80, 80, 180), width=1)
        d.line([(0, 0), (0, canvas.height - 1)], fill=(0, 170, 110, 160), width=1)
        d.line([(w - 1, 0), (w - 1, canvas.height - 1)], fill=(0, 170, 110, 160), width=1)
        canvas = Image.alpha_composite(canvas, overlay)
    return canvas


def rounded_card(canvas: Image.Image, box, fill, outline, radius=26, width=1):
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def label(draw: ImageDraw.ImageDraw, xy, text, size=20, color=INK, bold=False, anchor="la"):
    draw.text(xy, text, font=font(SEGOE_BOLD if bold else SEGOE, size), fill=color, anchor=anchor)


def make_header(theme: str, proposed: bool, logical_width=390, logical_height=150, scale=2):
    W, H = logical_width * scale, logical_height * scale
    bg = DARK_BG if theme == "dark" else LIGHT_BG
    canvas = Image.new("RGBA", (W, H), bg)
    x0, y0 = 18 * scale, 16 * scale
    lk = lockup(theme, proposed, 52 * scale, 9 * scale, 4.5 * scale)
    canvas.alpha_composite(lk, (x0, y0))
    # Quiet theme-toggle placeholder, like the header's right-hand button.
    r = 19 * scale
    cx, cy = W - 22 * scale - r, y0 + 20 * scale
    d = ImageDraw.Draw(canvas)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(16, 30, 74, 255) if theme == "dark" else (235, 241, 255, 255),
              outline=(48, 75, 135, 255) if theme == "dark" else (210, 222, 247, 255), width=scale)
    d.ellipse([cx - 7 * scale, cy - 7 * scale, cx + 7 * scale, cy + 7 * scale],
              fill=(255, 217, 138, 255) if theme == "dark" else (255, 255, 255, 255))
    # Accent bar + the real Windows header tagline.
    # BrandLockup includes a full motto line box; leave a visible 7 px (logical)
    # gap between that box and the tagline row.
    y_line = y0 + lk.height + 14 * scale
    d.rounded_rectangle([x0, y_line, x0 + 18 * scale, y_line + 3 * scale], radius=3 * scale,
                        fill=(36, 102, 240, 255))
    tag_color = (126, 145, 184, 255) if theme == "dark" else (96, 112, 143, 255)
    label(d, (x0 + 26 * scale, y_line - 5 * scale),
          "Max Anonim Proxy — простой клиент для Windows", 12.5 * scale, tag_color)
    return canvas.convert("RGB")


def paste_on(canvas: Image.Image, img: Image.Image, pos, bg):
    base = Image.new("RGBA", img.size, bg)
    base.alpha_composite(img)
    canvas.paste(base.convert("RGB"), pos)


def build():
    OUT.mkdir(exist_ok=True)
    for theme in ("light", "dark"):
        make_proposed_wordmark(theme).save(OUT / f"wordmark-proposed-{theme}.png")
        for proposed in (False, True):
            lk = lockup(theme, proposed, 104, 18, 9)
            bg = DARK_BG if theme == "dark" else LIGHT_BG
            base = Image.new("RGBA", (lk.width + 80, lk.height + 56), bg)
            base.alpha_composite(lk, (40, 28))
            base.convert("RGB").save(OUT / f"lockup-{'proposed' if proposed else 'current'}-{theme}.png")
        make_header(theme, True).save(OUT / f"header-proposed-{theme}.png")

    # --- main review board -------------------------------------------------
    W, H = 1800, 1620
    board = Image.new("RGB", (W, H), (237, 242, 252))
    d = ImageDraw.Draw(board)
    label(d, (72, 42), "MA Proxy — текстовый логотип", 46, INK, True)
    label(d, (74, 105), "Утверждённый макет · перенесён в приложение MA Proxy 1.4.0", 20, MUTED)
    label(d, (1728, 66), "23.12.2026", 18, MUTED, anchor="ra")

    sections = [
        ("Сейчас", "Блок 52 px · roxy выше нижнего края P · подпись уже растянута на ширину", 160),
        ("Предложение", "Блок 52 px · roxy +20% · подпись приподнята к базовой линии и заканчивается на уровне края x", 630),
    ]
    for title, sub, y in sections:
        label(d, (72, y), title, 31, INK, True)
        label(d, (72, y + 42), sub, 17, MUTED)
        for i, theme in enumerate(("light", "dark")):
            x = 72 + i * 846
            cy = y + 76
            bg = DARK_BG if theme == "dark" else LIGHT_BG
            card = Image.new("RGBA", (810, 330), (0, 0, 0, 0))
            rounded_card(card, [0, 0, 809, 329], bg, (210, 222, 247, 255) if theme == "light" else (35, 55, 105, 255), radius=28)
            proposed = title == "Предложение"
            lk = lockup(theme, proposed, 104, 18, 9)
            # 2x header-scale lockup; centered vertically a little above the caption.
            px = (810 - lk.width) // 2
            py = 54
            card.alpha_composite(lk, (px, py))
            cd = ImageDraw.Draw(card)
            cap_color = (143, 163, 200, 255) if theme == "dark" else (107, 120, 148, 255)
            cd.text((36, 286), f"{'Тёмная' if theme == 'dark' else 'Светлая'} тема · масштаб 2× к шапке",
                    font=font(SEGOE, 17), fill=cap_color, anchor="lm")
            board.paste(card.convert("RGB"), (x, cy), card.getchannel("A"))
            if proposed:
                # small metrics callouts in the card's top corners
                accent = (143, 194, 255, 255) if theme == "dark" else (36, 102, 240, 255)
                cd.text((36, 30), "логотип −5.6% по ширине", font=font(SEGOE_BOLD, 17), fill=accent, anchor="lm")
                cd.text((774, 30), "roxy +20%   ·   MAX ANONIM PROXY: M → до y", font=font(SEGOE_BOLD, 17), fill=accent, anchor="rm")

    # --- proposed header in context ---------------------------------------
    y = 1100
    label(d, (72, y), "Как это будет в шапке", 31, INK, True)
    label(d, (72, y + 42), "Предложение · ширина окна 390 px, масштаб 2× · блок логотипа 52 px сохранён", 17, MUTED)
    for i, theme in enumerate(("light", "dark")):
        x = 72 + i * 846
        hdr = make_header(theme, True)
        card = Image.new("RGBA", (810, 360), (0, 0, 0, 0))
        rounded_card(card, [0, 0, 809, 359], CARD_LIGHT if theme == "light" else CARD_DARK,
                     (210, 222, 247, 255) if theme == "light" else (35, 55, 105, 255), radius=28)
        card.paste(hdr, (15, 28))
        board.paste(card.convert("RGB"), (x, y + 76), card.getchannel("A"))

    label(d, (72, 1580), "Файлы макета: wordmark-proposed-light/dark.png · header-proposed-light/dark.png · geometry.png", 16, MUTED)
    board.save(OUT / "preview.png")

    # --- geometry comparison ----------------------------------------------
    GW, GH = 1800, 1120
    geo = Image.new("RGB", (GW, GH), (244, 247, 255))
    gd = ImageDraw.Draw(geo)
    label(gd, (72, 42), "Геометрия: сейчас и предложение", 46, INK, True)
    label(gd, (72, 106), "Увеличение 2× к шапке · красная пунктирная линия — низ буквы P · зелёные — начало M и правый край y", 19, MUTED)
    for i, (title, proposed) in enumerate((("Сейчас", False), ("Предложение", True))):
        y = 185 + i * 420
        label(gd, (72, y), title, 29, INK, True)
        lk = lockup("light", proposed, 208, 36, 18, with_guides=True)
        bg = (255, 255, 255, 255)
        base = Image.new("RGBA", lk.size, bg)
        base.alpha_composite(lk)
        geo.paste(base.convert("RGB"), (250, y + 40))
        # explanatory metrics
        if proposed:
            lines = [
                "низ P = базовая линия r/x",
                "roxy крупнее на 20%",
                "подпись вплотную под базовой линией",
                "382 px при 2×, заканчивается на уровне x",
                "высота артборда 411 → 471 px",
            ]
        else:
            lines = [
                "низ P выше базовой линии r/x",
                "разница 43 px в исходнике",
                "подпись растянута на ширину 1823",
                "высота артборда 411 px",
            ]
        for j, text in enumerate(lines):
            label(gd, (1200, y + 70 + j * 34), text, 20, INK if j == 0 else MUTED, bold=(j == 0))
        # dimension labels under the lockup
        label(gd, (250, y + 40 + lk.height + 20), f"ширина {lk.width} px", 18, MUTED)
    geo.save(OUT / "geometry.png")

    # --- concise readme ----------------------------------------------------
    readme = """# MA Proxy — макет текстового логотипа

Макет утверждён и перенесён в приложение в версии 1.4.0. Эта папка оставлена как исходник макета.

## Что предложено

1. **`roxy` крупнее на 20%.** В прошлом макете `roxy` был просто сдвинут вниз; теперь он
   масштабируется на 1.20 относительно исходного wordmark. При этом его базовая линия `r/x`
   остаётся на нижнем крае P. У `o` остаётся обычный оптический выход, у `y` — естественный descender.
2. **«MA Proxy» всё ещё немного мельче.** Блок логотипа в шапке остаётся 52 px. Артборд теперь
   1972 × 471 вместо 1823 × 411; при той же высоте блока видимая ширина lockup становится
   **217.7 px вместо 230.6 px** (−5.6%). В масштабе 2× это **435 px** — ровно ширина белого поля
   в правке пользователя.
3. **`MAX ANONIM PROXY` как в присланном образце.** Подпись приподнята вплотную к базовой линии:
   её низ совпадает с низом descender `y`, начинается от M и заканчивается на уровне правого
   края большого `x` (с зазором ~13 px до descender `y`). При 2× к шапке её ширина 382 px
   при ширине wordmark 435 px.

## Файлы

- `preview.png` — общий лист: сейчас / предложение на светлом и тёмном фоне + шапка в контексте.
- `geometry.png` — увеличенная геометрия с направляющими.
- `wordmark-proposed-light.png`, `wordmark-proposed-dark.png` — кандидат wordmark 1972×471, прозрачный фон.
- `lockup-current-*.png`, `lockup-proposed-*.png` — крупные lockup на фоне (2× к шапке).
- `header-proposed-light.png`, `header-proposed-dark.png` — шапка 390 px в масштабе 2×.
- `build_mockup.py` — воспроизводимый генератор.

## Что было сохранено при переносе

- Цвета, градиент MA, шрифт и форма букв сохранены.
- В приложении используются `wordmark-new-light/dark.png` (1972 × 471) и композитные
  `lockup-new-light/dark.png`; высота блока логотипа в шапке остаётся 52 px.
- PDF брендбука пока не перерисован; примечание о новом wordmark добавлено в README брендбука.
"""
    (OUT / "README.md").write_text(readme, encoding="utf-8")


if __name__ == "__main__":
    build()

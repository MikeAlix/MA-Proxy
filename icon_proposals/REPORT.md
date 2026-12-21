# MA Proxy — Flow icon padding & rim proposals

**Status:** proposals only. Nothing outside `icon_proposals/` was changed and nothing was committed.
All artwork was generated with Python Pillow (13.0.0) from the brand geometry in
`logos/variant-3-flow/icon.svg`; the shipped icons were read as input only.

> **Applied in MA Proxy 1.3.0:** candidate C is used for the Windows ICO and
> standalone branding (`icon.ico`, `app_icon.ico`, `icon-256/512.png`); candidate B
> is used for Android legacy round icons; the adaptive background/foreground pair
> is used for Android 8+. The dedicated `tray.ico` was intentionally kept at the
> previous, larger-A artwork for legibility at 16–20 px.

**Short answer:** scale the A to **80%** of its current size for standalone icons, add a
**subtle inner rim (12 px wide, inset 8 px, white 30%)** to square and round icons, and fix
Android separately with a **real adaptive pair** (full-bleed gradient background + 66 dp-safe
foreground with the A at **74%**). Use **candidate C** for Windows/squared contexts, **candidate B**
for Android legacy round, and the adaptive pair for Android 8+. Do **not** ship a round Windows ICO.

---

## 1. Recommendation

### Padding — A at 80% (20% smaller), not just a few pixels

The current A fills the 1024 master from x = 228…796 and y = 170…852
(22.3% side margins, 16.7% top/bottom; 66.7% of the canvas height). Candidate A/C/B scale the
whole A group (including stroke and crossbar) to **0.80×** about its centre:

| Metric on 1024 canvas | Current (A 100%) | Proposed standalone (A 80%) | Change |
|---|---:|---:|---:|
| A ink bounding box | x 228–796, y 170–852 | x 285–739, y 238–784 | — |
| A ink width × height | 568 × 683 px (55.5% × 66.7%) | 454 × 546 px (44.4% × 53.3%) | −20% linear |
| Left/right ink margin | 228 px (22.3%) | **285 px (27.8%)** | +57 px / +5.5 pp |
| Top/bottom ink margin | 170 / 172 px (16.7%) | **238 / 240 px (23.3%)** | +68 px / +6.7 pp |
| Farthest ink from centre → circle diameter needed | 421.6 px → 82.3% | 337.3 px → **65.9%** | −16.5 pp |
| A stroke / crossbar thickness | 110.2 / 103.7 px | 88.1 / 82.9 px | −20% |

At **48 px** the proposed A is still 25.6 px tall, 21.3 px wide, with a 4.1 px stroke and a
3.9 px white crossbar — comfortably recognisable (see `preview.png` and `hero.png`).
At 16 px the A is ~8.5 px tall; it reads as a small A-shaped mark, but 16–20 px is now at the
edge of legibility. If a separate tray icon matters, keep a dedicated larger-A tray mark; the
ICO still includes 16/20 px frames for completeness.

### Rim — yes for standalone icons, as a deliberate brand exception

`icon.svg` already contains a very faint 10 px white hairline at 14% opacity (inset 1–11 px).
Candidate A retains that source hairline; **candidates B and C raise it to a deliberate rim:
12 px wide, inset 8 px, white at 30% opacity** (1.17% of canvas width; concentric with the tile
corner radius / circle).

Measured WCAG contrast ratios at the silhouette edge (from `evidence/metrics.json`):

| Edge sample | Background | Current interior / hairline | Candidate C rim (30%) |
|---|---|---:|---:|
| Bottom (darkest tile area) | brand dark `#070C22` | 1.04 : 1 / 1.50 : 1 | **2.72 : 1** |
| Bottom | Windows dark `#202020` | 1.15 : 1 / 1.26 : 1 | **2.29 : 1** |
| Left | `#070C22` | 1.47 : 1 / 2.15 : 1 | **3.60 : 1** |
| Top | `#070C22` | 1.69 : 1 / 2.43 : 1 | **3.93 : 1** |
| Bottom | light `#F4F6FB` | 17.27 : 1 / 11.93 : 1 | 6.59 : 1 (still strong) |

The un-rimmed tile's bottom/right edge is essentially invisible on a dark surface (1.04 : 1).
The 30% rim makes the silhouette readable while staying quiet — it is visible at 48 px and
clearly helpful on the round version (compare **B vs D** in `preview.png`). It is still below
3 : 1 at the darkest edge on dark backgrounds, so treat it as an enhancement, not a guarantee.
On light backgrounds the dark tile already separates strongly; the rim is not needed there and
slightly lowers edge contrast (still 6.6 : 1). The rim is drawn **inside** the silhouette so the
icon's bounding box and launcher geometry do not change.

> **Brandbook conflict to sign off:** `brandbook/README.md` currently says not to add an outline.
> The source already has the 14% hairline, so candidate A keeps the current look. The stronger
> 30% rim in B/C is a proposed amendment to that rule. If the "no outline" rule must stay, use
> **A** (square) and **D** (round, no rim) instead, accepting weaker edge definition on dark.

### Round icon — Android adaptive / legacy / Windows ICO

| Target | Round icon? | What to ship |
|---|---|---|
| **Android adaptive (API 26+)** | Not as artwork — **roundness is the launcher's mask** | `android/` adaptive pair: full-bleed gradient background + transparent foreground with the A at 74%. Do not bake a circle, tile corners, or rim into adaptive layers. |
| **Android legacy (API <26)** | **Yes** for round-icon devices | `ic_launcher_round.png` = candidate **B** (circle + rim); `ic_launcher.png` = candidate **C** (rounded square + rim). Sizes mdpi…xxxhdpi: 48, 72, 96, 144, 192 px. |
| **Windows ICO** | **No** | `windows/ma-proxy-flow-safe.ico` = candidate **C** (rounded square + rim). Round is not the Windows convention, wastes corner pixels at 16–48 px, and the square silhouette is more legible. Candidate B remains available as a round PNG for web/social use. |

### Best proposal

- **Standalone / Windows:** candidate **C** — rounded square, A at 80%, 30% rim.
- **Round PNG / Android legacy round:** candidate **B** — circle, A at 80%, 30% rim.
- **Android adaptive:** `android/` — background (full-bleed gradient) + foreground (A at 74%,
  inside the 66 dp safe circle), with the proposed `mipmap-anydpi-v26` XMLs.
- **No-new-rim fallback:** candidate **A** (square) and candidate **D** (round, reference).

---

## 2. Candidates at a glance

| ID | Folder | Shape | A scale | Edge treatment | Role |
|---|---|---|---:|---|---|
| — | shipped source | rounded square | 100% | source 14% hairline | baseline / current |
| **A** | `candidates/a-padded-square/` | rounded square | 80% | source hairline 14% | padded, no new rim |
| **B** | `candidates/b-round-rim/` | circle | 80% | rim 30% | round / Android legacy round |
| **C** | `candidates/c-square-rim/` | rounded square | 80% | rim 30% | **recommended standalone / Windows** |
| **D** | `candidates/d-round-plain/` | circle | 80% | none | reference isolating rim effect |

Each candidate folder contains `icon-1024.png`, `icon-512.png`, `icon-256.png`, `icon-128.png`,
`icon-64.png`, `icon-48.png`, `icon-32.png`, `icon-16.png` (RGBA, transparent outside the tile).
All sizes are downsampled directly from one 4096 × 4096 supersampled render with Lanczos
(16 samples per output pixel at 1024). Geometry: tile corner radius 228/1024 = 22.27%;
gradient, radial glow, A gradient, white crossbar and stroke widths are unchanged from the
source SVG; only scale, rim and mask differ.

**Contact sheet:** `preview.png` — 1600 × 1750, labelled **CURRENT / A / B / C / D** at native
48, 64, 128 and 256 px on dark `#0B1224` and light `#F4F6FB`. `hero.png` (1840 × 1096) is a
larger 336 px comparison for review.

---

## 3. Android adaptive rules and why the installed icon clips

Official rules: adaptive icon layers are **108 × 108 dp**; the launcher shows only the central
**72 × 72 dp** (the outer 18 dp per side is bleed for parallax/effects) and masks it to the
launcher's shape. The foreground safe zone is the central **66 dp diameter circle**
(66/108 = 61.1% of the layer; the 72 dp viewport is 66.7%). Sources:
[Android Developers — Adaptive icons](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive)
and [Google Design — Designing Adaptive Icons](https://medium.com/google-design/designing-adaptive-icons-515af294c783).

**Legacy launcher masks:** pre-API-26 launcher PNGs can be cropped to a circle/squircle, cutting
the tile corners. At A = 80% the farthest ink lies 337.3 px (32.9% of the canvas) from the centre
and needs a **65.9%-diameter circle**; the letter therefore survives any legacy mask that shows at
least that much of the 1024 canvas, even though the tile corners are cut. Candidate B additionally
provides a full-diameter circle for `ic_launcher_round.png`.

**Current setup in the repo:** `mipmap-anydpi-v26/ic_launcher*.xml` uses the 108 dp rounded-tile
PNG (which already contains the A at 100%) as `<background>`, and `@android:color/transparent`
as `<foreground>`. The launcher therefore shows only the central 72 dp of that tile and then
applies its mask. The A is 71.99 dp tall — the full viewport height — so its apex/feet are cut.
Our simulation on the central 72 dp viewport (`evidence/adaptive-masks.png`) finds that a circle
mask hides **9.8%** of the A ink pixels, while squircle and rounded-square masks hide **0.8%**
each. The proposed foreground loses **0.0%** under all three.

### Mapping the adaptive rules onto a 1024 canvas

| Adaptive unit | 108 dp layer = 1024 design px | Percentage |
|---|---:|---:|
| Full layer | 1024 px | 100% |
| Visible viewport (72 dp) | **682.7 px** square | 66.7% (170.7 px cut per side) |
| Foreground safe circle (66 dp) | **625.8 px diameter** (radius 312.9 px) | 61.1% |
| Bleed per side (18 dp) | 170.7 px | 16.7% |

A standalone candidate at A = 80% needs a circle of **674.5 px** diameter (65.9%) to contain
all ink — larger than the 625.8 px safe circle. It therefore **cannot** be reused as the
adaptive foreground; the adaptive foreground uses a dedicated **A = 74%**:

- A ink box: **44.3 × 53.3 dp** (420.4 × 505.1 px in 1024 design units; 177.4 × 213.1 px at xxxhdpi).
- Max radial reach from layer centre: **32.82 dp** vs 33.00 dp safe radius → **0.18 dp slack**.
- Within the 72 dp viewport the A spans **74.0%** of the height, leaving ~9.4 dp top/bottom.
- Stroke 8.6 dp, crossbar 8.1 dp — bold at mdpi legacy size (48 px).
- Measured at xxxhdpi: farthest alpha > 128 pixel is 131.58 px from centre vs 132.0 px safe radius.

**Do not bake the rim into adaptive layers.** Launcher masks vary (circle, squircle, rounded
square, teardrop, etc.); a rim would be cut at different places or imply the wrong silhouette.
The adaptive background is an opaque, full-bleed brand gradient with no tile corners and no rim.
Its central 72 dp is mapped to the full brand tile gradient, so the visible viewport looks like
the brand tile; the outer 18 dp bleed simply continues the gradient.

### Proposed Android resources (not applied)

```
android/
  mipmap-anydpi-v26/ic_launcher.xml, ic_launcher_round.xml   # background + foreground
  drawable-mdpi/…-xxxhdpi/ic_launcher_background.png         # opaque full-bleed gradient, 108 dp
  drawable-mdpi/…-xxxhdpi/ic_launcher_foreground.png         # transparent, A at 74% in 66 dp circle
  mipmap-mdpi/…-xxxhdpi/ic_launcher.png                      # candidate C, 48…192 px
  mipmap-mdpi/…-xxxhdpi/ic_launcher_round.png                # candidate B, 48…192 px
```

| Density | 108 dp layer | 72 dp viewport | 66 dp safe circle | Legacy PNG |
|---|---:|---:|---:|---:|
| mdpi (1.0) | 108 px | 72 px | 66 px | 48 px |
| hdpi (1.5) | 162 px | 108 px | 99 px | 72 px |
| xhdpi (2.0) | 216 px | 144 px | 132 px | 96 px |
| xxhdpi (3.0) | 324 px | 216 px | 198 px | 144 px |
| xxxhdpi (4.0) | 432 px | 288 px | 264 px | 192 px |

**Integration when approved:** copy the files in `android/` over the same paths in
`thin_vpn/android/app/src/main/res/`; `AndroidManifest.xml` already references
`@mipmap/ic_launcher` and `@mipmap/ic_launcher_round`. No manifest or XML structure change is
needed. A monochrome layer for Android 13 themed icons is not included; add it separately if
wanted. See `evidence/adaptive-safe-zone.png` for the geometry diagram.

---

## 4. Windows ICO

`windows/ma-proxy-flow-safe.ico` — candidate C, **9 frames: 16, 20, 24, 32, 40, 48, 64, 128,
256 px**, 32-bit RGBA, PNG-compressed like the existing icon.ico (which has 7 frames and lacks
20/40). Verified: ICO header count = 9, all frames PNG, Pillow reopens every size; file size
69,344 bytes. Individual frames: `windows/frames/icon-*.png`; inspection sheet:
`evidence/ico-frames.png` (native sizes plus 4× nearest-neighbour zoom of 16–48 px).

Do not replace `thin_vpn/assets/branding/icon.ico`, `tray.ico`,
`thin_vpn/windows/runner/resources/app_icon.ico`, Android `res/`, brandbook, or logos until
approved. Windows icon guidance used for the sanity check:
[Microsoft Learn — Design guidelines for Windows app icons](https://learn.microsoft.com/en-us/windows/apps/design/iconography/app-icon-design).

---

## 5. Verification and evidence

- **Source fidelity:** rendering the SVG geometry at A = 100% with the source hairline and
  comparing with `logos/variant-3-flow/icon-1024.png` gives a mean absolute difference of
  **0.484 / 255**; 0.61% of pixels differ by > 8/255 and 0.45% by > 16/255 (subpixel edge AA and
  8-bit gradient rounding only). See `build_icons.py` (`validate` mode) and
  `evidence/metrics.json` → `source_recreation_validation`.
- **Antialiasing:** all icons are rendered on a 4096 × 4096 canvas (4× supersampling) and
  reduced with Pillow Lanczos. RGBA transparency is preserved outside the rounded/circular tile.
- **Sizes:** all four candidate folders contain 1024/512/256/128/64/48/32/16 px PNGs;
  Android adaptive layers and legacy PNGs exist at all five densities with the expected
  dimensions; foreground corners are transparent and background is fully opaque.
- **Clipping simulation:** `evidence/adaptive-masks.png` (circle, squircle, rounded-square
  masks; current vs proposed; dark and light) and `evidence/metrics.json` →
  `adaptive.clipping_simulation_share_of_A_ink_lost`.
- **Contrast:** `evidence/metrics.json` → `contrast` (sampled from the 1024 PNGs).
- **Reproduce:** `python icon_proposals/build_icons.py all` (writes only inside `icon_proposals/`).
  `python icon_proposals/build_icons.py validate` re-runs the source-fidelity comparison into
  `icon_proposals/_work/` (the work folder is disposable and was removed from the delivered set).

### File map

```
icon_proposals/
  REPORT.md                     this report
  preview.png                   required contact sheet (1600 × 1750)
  hero.png                      large 336 px comparison (1840 × 1096)
  build_icons.py                deterministic Pillow generator / validator
  candidates/
    a-padded-square/            icon-{1024,512,256,128,64,48,32,16}.png
    b-round-rim/                …
    c-square-rim/               …
    d-round-plain/              …
  windows/
    ma-proxy-flow-safe.ico      recommended ICO (candidate C, 9 frames)
    frames/icon-{16,20,24,32,40,48,64,128,256}.png
  android/
    mipmap-anydpi-v26/ic_launcher.xml, ic_launcher_round.xml
    drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher_background.png, ic_launcher_foreground.png
    mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png, ic_launcher_round.png
  evidence/
    adaptive-masks.png          current vs proposed under launcher masks
    adaptive-safe-zone.png      108 dp / 72 dp / 66 dp geometry diagram
    ico-frames.png              ICO frame legibility sheet
    metrics.json                geometry, contrast, clipping, ICO verification
```

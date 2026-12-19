#!/usr/bin/env python3
"""Generates every Ledger MRU icon from the GIMP logo (v1.3: ledger + bar chart,
with the Gamunitz badge bottom right, from branding/gamunitz/gamunitz-symbol.png).

The source is branding/logo.xcf, drawn in GIMP 3.2 on a 1024 px canvas, layers
from bottom to top: Background (terracotta rounded square), Cover (green edge
under the pages), Pages (cream), Ink (text lines, spine, bars). After editing
it, export each layer to branding/logo/ (File → Export As, one layer visible at a
time) as cover.png, pages.png, ink.png, and the whole image as full.png.

Everything else is derived:

  ledger-mru.png              full icon, 256 px
  ledger-mru.svg              the same, 512 px PNG wrapped in an SVG (Linux packages)
  assets/icon/ledger-mru.png  full icon, 256 px, shown in Settings → About
  --android <res dir>         mipmap-*/ic_launcher.png (Android 7)
                              drawable-nodpi/ic_launcher_foreground.png (adaptive icon)
                              drawable-nodpi/ic_launcher_monochrome.png (themed icon)
  --png <file>                one more 256 px copy (the Slint window icon)
  --svg <file>                one more copy of ledger-mru.svg

    python3 branding/make_icons.py [--android android/app/src/main/res] [--png <file>] [--svg <file>]

Needs Pillow.
"""
import argparse
import base64
import io
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

BRAND = Path(__file__).resolve().parent
LOGO = BRAND / "logo"
COMPANY = BRAND / "gamunitz" / "gamunitz-symbol.png"

# Company badge, bottom right of the book (1024 px grid of the logo layers):
# a cream disc with the Gamunitz G, cut out of the book by a terracotta ring.
BADGE_CX, BADGE_CY, BADGE_R, BADGE_GAP = 790, 790, 165, 20
TERRACOTTA, CREAM = "#C67139", "#F5EAD8"

# Adaptive icon: 108 dp canvas, the mark must stay inside the 66 dp safe circle.
ADAPTIVE_PX = 432                     # 108 dp at xxxhdpi
SAFE_DIAMETER = 66 / 108 * ADAPTIVE_PX
MARGIN = 0.94                         # a little air inside the circle


def layer(name):
    return Image.open(LOGO / f"{name}.png").convert("RGBA")


def badge(size=1024):
    """The company badge on a transparent canvas, plus its alpha without the G (monochrome)."""
    out = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(out)
    cx, cy, r, gap = BADGE_CX, BADGE_CY, BADGE_R, BADGE_GAP
    d.ellipse((cx - r - gap, cy - r - gap, cx + r + gap, cy + r + gap), fill=TERRACOTTA)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=CREAM)
    disc = Image.new("L", (size, size))
    ImageDraw.Draw(disc).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    g = Image.open(COMPANY).convert("RGBA")
    g = g.crop(g.getbbox())
    k = 1.25 * r / max(g.size)
    g = g.resize((round(g.width * k), round(g.height * k)), Image.LANCZOS)
    at = (round(cx - g.width / 2 + r * 0.03), round(cy - g.height / 2))
    out.alpha_composite(g, at)
    g_alpha = Image.new("L", (size, size))
    g_alpha.paste(g.getchannel("A"), at)
    return out, ImageChops.subtract(disc, g_alpha), disc


def save(img, path, size=None):
    path.parent.mkdir(parents=True, exist_ok=True)
    if size:
        img = img.resize((size, size), Image.LANCZOS)
    img.save(path, optimize=True)
    print("wrote", path, f"({img.width}px)")


def svg_wrap(img, path):
    buf = io.BytesIO()
    img.resize((512, 512), Image.LANCZOS).save(buf, "PNG", optimize=True)
    data = base64.b64encode(buf.getvalue()).decode()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('<svg xmlns="http://www.w3.org/2000/svg" '
                    'xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 512 512">'
                    f'<image width="512" height="512" xlink:href="data:image/png;base64,{data}"/>'
                    "</svg>\n")
    print("wrote", path)


def fit_in_safe_zone(mark):
    """Crops the mark to its content and centres it inside the adaptive safe circle."""
    box = mark.getbbox()
    mark = mark.crop(box)
    diagonal = (mark.width ** 2 + mark.height ** 2) ** 0.5
    scale = SAFE_DIAMETER * MARGIN / diagonal
    mark = mark.resize((round(mark.width * scale), round(mark.height * scale)), Image.LANCZOS)
    out = Image.new("RGBA", (ADAPTIVE_PX, ADAPTIVE_PX))
    out.alpha_composite(mark, ((ADAPTIVE_PX - mark.width) // 2, (ADAPTIVE_PX - mark.height) // 2))
    return out


def monochrome(cover, pages, ink):
    """One-colour version for Android themed icons: the book's shape with the ink cut out,
    and the badge disc with the G cut out (separated from the book by a gap)."""
    _, chip, disc = badge()
    shape = ImageChops.lighter(cover.getchannel("A"), pages.getchannel("A"))
    shape = ImageChops.subtract(shape, ink.getchannel("A"))
    ring = Image.new("L", disc.size)
    cx, cy, r = BADGE_CX, BADGE_CY, BADGE_R + BADGE_GAP
    ImageDraw.Draw(ring).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    shape = ImageChops.subtract(shape, ring)
    shape = ImageChops.lighter(shape, chip)
    out = Image.new("RGBA", shape.size, (255, 255, 255, 0))
    out.putalpha(shape)
    return out


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--android", type=Path)
    args.add_argument("--png", type=Path)
    args.add_argument("--svg", type=Path)
    args = args.parse_args()

    full = layer("full")
    company, _, _ = badge()
    full.alpha_composite(company)
    save(full, BRAND / "ledger-mru.png", 256)
    save(full, BRAND.parent / "assets/icon/ledger-mru.png", 256)
    svg_wrap(full, BRAND / "ledger-mru.svg")
    if args.png:
        save(full, args.png, 256)
    if args.svg:
        svg_wrap(full, args.svg)

    if args.android:
        res = args.android
        cover, pages, ink = layer("cover"), layer("pages"), layer("ink")
        mark = Image.alpha_composite(Image.alpha_composite(cover, pages), ink)
        mark.alpha_composite(badge()[0])
        save(fit_in_safe_zone(mark), res / "drawable-nodpi/ic_launcher_foreground.png")
        save(fit_in_safe_zone(monochrome(cover, pages, ink)),
             res / "drawable-nodpi/ic_launcher_monochrome.png")
        for folder, size in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]:
            save(full, res / f"mipmap-{folder}/ic_launcher.png", size)


if __name__ == "__main__":
    main()

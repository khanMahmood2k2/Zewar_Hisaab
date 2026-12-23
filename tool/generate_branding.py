"""Generates the Zewar Hisaab brand artwork (launcher icon, splash logo).

Usage (needs Pillow):
    python3 -m venv /tmp/zh_venv && /tmp/zh_venv/bin/pip install pillow
    /tmp/zh_venv/bin/python tool/generate_branding.py
    dart run flutter_launcher_icons

Edit the colour constants below to re-brand; they mirror lib/theme/app_colors.dart.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

MAROON = (109, 26, 54)
MAROON_DARK = (74, 15, 36)
MAROON_LIGHT = (140, 38, 72)
GOLD_LIGHT = (246, 222, 133)
GOLD = (201, 162, 39)
GOLD_DARK = (146, 108, 14)

OUT = Path(__file__).resolve().parent.parent / "assets" / "branding"
SS = 4  # supersampling factor for smooth edges


def _vertical_gradient(size, top, bottom):
    mask = Image.linear_gradient("L").resize((size, size))
    return Image.composite(
        Image.new("RGBA", (size, size), bottom + (255,)),
        Image.new("RGBA", (size, size), top + (255,)),
        mask,
    )


def draw_mark(size):
    """Gold ring with a diamond. Returns an RGBA image (size x size)."""
    s = size * SS
    p = lambda x, y: (x * s, y * s)  # unit coords -> pixels

    # --- ring: gold gradient clipped to an annulus -------------------------
    ring_mask = Image.new("L", (s, s), 0)
    rd = ImageDraw.Draw(ring_mask)
    cx, cy, r_out, r_in = 0.5, 0.62, 0.28, 0.205
    rd.ellipse([p(cx - r_out, cy - r_out), p(cx + r_out, cy + r_out)], fill=255)
    rd.ellipse([p(cx - r_in, cy - r_in), p(cx + r_in, cy + r_in)], fill=0)
    ring = _vertical_gradient(s, GOLD_LIGHT, GOLD_DARK)
    ring.putalpha(ring_mask)

    # soft highlight along the upper-left of the band
    hl = Image.new("L", (s, s), 0)
    hd = ImageDraw.Draw(hl)
    mid = (r_out + r_in) / 2
    hd.arc(
        [p(cx - mid, cy - mid), p(cx + mid, cy + mid)],
        start=190, end=265, fill=150, width=int(0.018 * s),
    )
    hl = hl.filter(ImageFilter.GaussianBlur(0.004 * s))
    highlight = Image.new("RGBA", (s, s), (255, 250, 225, 255))
    highlight.putalpha(ImageChops.multiply(hl, ring_mask))

    # --- diamond ------------------------------------------------------------
    gem = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gem)
    tl, tr = (0.385, 0.185), (0.615, 0.185)
    l, r = (0.315, 0.275), (0.685, 0.275)
    b = (0.5, 0.47)
    facets = [
        ([tl, tr, r, l], (252, 249, 255)),            # table / crown
        ([l, (0.5, 0.275), b], (206, 198, 232)),       # pavilion left
        ([(0.5, 0.275), r, b], (232, 225, 250)),       # pavilion right
        ([tl, (0.5, 0.275), l], (236, 231, 250)),      # crown left facet
        ([tr, (0.5, 0.275), r], (222, 215, 244)),      # crown right facet
    ]
    for pts, colour in facets:
        gd.polygon([p(*q) for q in pts], fill=colour + (255,))
    line = (150, 138, 190, 255)
    w = max(1, int(0.004 * s))
    for a, c in [(tl, l), (tr, r), (l, r), (l, b), (r, b), (tl, tr), ((0.5, 0.275), b)]:
        gd.line([p(*a), p(*c)], fill=line, width=w)

    mark = Image.alpha_composite(ring, highlight)
    mark = Image.alpha_composite(mark, gem)

    # --- gentle drop shadow ---------------------------------------------------
    shadow_a = mark.split()[3].filter(ImageFilter.GaussianBlur(0.012 * s))
    shadow = Image.new("RGBA", (s, s), (20, 0, 8, 0))
    shadow.putalpha(shadow_a.point(lambda v: int(v * 0.45)))
    shadow = ImageChops.offset(shadow, 0, int(0.014 * s))
    out = Image.alpha_composite(shadow, mark)
    return out.resize((size, size), Image.LANCZOS)


def background(size):
    s = size
    mask = Image.radial_gradient("L").resize((s, s))
    return Image.composite(
        Image.new("RGBA", (s, s), MAROON_DARK + (255,)),
        Image.new("RGBA", (s, s), MAROON_LIGHT + (255,)),
        mask,
    )


def place_mark(canvas_size, mark_width):
    """Mark centred (by its visible bbox) on a transparent canvas."""
    mark = draw_mark(mark_width)
    bbox = mark.getbbox()
    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    bx = (bbox[0] + bbox[2]) / 2
    by = (bbox[1] + bbox[3]) / 2
    canvas.paste(mark, (int(canvas_size / 2 - bx), int(canvas_size / 2 - by)), mark)
    return canvas


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    size = 1024

    # Adaptive icon foreground: visible mark must stay inside the 66dp safe zone.
    fg = place_mark(size, 780)
    fg.save(OUT / "icon_foreground.png")

    # Monochrome (Android 13 themed icons): alpha silhouette only.
    alpha = fg.split()[3]
    mono = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    mono.putalpha(alpha.point(lambda v: 255 if v > 40 else 0))
    mono.save(OUT / "icon_monochrome.png")

    # Legacy / full-bleed icon: rounded square.
    legacy = background(size)
    legacy.alpha_composite(place_mark(size, 800))
    rounded = Image.new("L", (size, size), 0)
    ImageDraw.Draw(rounded).rounded_rectangle([0, 0, size - 1, size - 1], radius=int(size * 0.22), fill=255)
    legacy.putalpha(rounded)
    legacy.save(OUT / "icon.png")

    # Tight, transparent mark for the in-app splash and login screens.
    tight = draw_mark(768)
    tight = tight.crop(tight.getbbox())
    tight.save(OUT / "logo_mark.png")

    # Native (pre-Flutter) splash bitmap, drawn with android:gravity="center".
    native = OUT.parent.parent / "android" / "app" / "src" / "main" / "res" / "drawable-nodpi"
    native.mkdir(parents=True, exist_ok=True)
    small = tight.copy()
    small.thumbnail((360, 360), Image.LANCZOS)
    small.save(native / "splash_logo.png")
    print("Wrote", sorted(p.name for p in OUT.iterdir()), "and splash_logo.png")


if __name__ == "__main__":
    main()

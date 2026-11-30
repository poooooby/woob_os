"""Packs the pictures in tools/atlas/ into one atlas: assets/ui_atlas.png and its map, src/ui_atlas.lua.

Each picture is trimmed to what it shows, fitted into its cell (a sixteenth of the cell left round it, so
mipmaps don't bleed between neighbours) and centred. Cells come in a few sizes, packed in rows: big squares
for what's drawn large (the types' symbols, the Poké Ball's watermark, the pockets'), wide ones for the type
badge's blank pill and the matchup chips, small squares for the stars and the signs. Pixels with nothing showing keep the
picture's own colour, so a picture tinted or scaled down gets no dark fringe.

The symbols and the badge's pill are made white silhouettes (whatever colour a source is): they're tinted where
they're drawn. The chips keep their own colours.

    python tools/build_atlas.py

Names in the map: type<id> (the game's type ids, 0..18, 9 the "???"), typeBadge (the blank pill a type's name is
written on), ball, pocketItems, pocketBerries, pocketKey, pocketTm, pocketPyramid, chipAtk, chipDef,
starFull, starBlank, star3, star4, male, female.
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(HERE, "atlas")
W = 1280

BIG, BADGE, CHIP, MID, SMALL = (256, 256), (256, 96), (256, 128), (128, 128), (64, 64)
# file -> (name in the map, cell, made white)
FILES = {
    "ball.png": ("ball", BIG, True),
    "pocket_items.png": ("pocketItems", BIG, True),
    "pocket_berries.png": ("pocketBerries", BIG, True),
    "pocket_key.png": ("pocketKey", BIG, True),
    "pocket_tm.png": ("pocketTm", BIG, True),
    "pocket_pyramid.png": ("pocketPyramid", BIG, True),
    "type_badge.png": ("typeBadge", BADGE, True),
    "chip_atk.png": ("chipAtk", CHIP, False),
    "chip_def.png": ("chipDef", CHIP, False),
    "star3.png": ("star3", MID, True),
    "star4.png": ("star4", MID, True),
    "star_full.png": ("starFull", SMALL, False),
    "star_blank.png": ("starBlank", SMALL, True),
    "male.png": ("male", SMALL, True),
    "female.png": ("female", SMALL, True),
}


def pixels(im):
    return list(im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata())


def fitted(im, cell, white):
    im = im.convert("RGBA")
    if white:
        im = Image.merge("RGBA", (*Image.new("RGB", im.size, (255, 255, 255)).split(), im.getchannel("A")))
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if box:
        im = im.crop(box)
    cw, ch = cell
    m = min(cw, ch) // 16
    k = min((cw - m * 2) / im.size[0], (ch - m * 2) / im.size[1])
    w, h = max(1, round(im.size[0] * k)), max(1, round(im.size[1] * k))
    # (resized premultiplied, so edges blend with the picture's own colour, not black)
    im = im.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    # (a white picture's colour under its clear pixels: no dark fringe when tinted or scaled down)
    px = pixels(im)
    main = (255, 255, 255)
    if white:
        im.putdata([(255, 255, 255, p[3]) if p[3] < 40 else p for p in px])
    else:
        solid = [p for p in px if p[3] > 200]
        main = tuple(solid[len(solid) // 2][:3]) if solid else main
    out = Image.new("RGBA", (cw, ch), (*main, 0))
    out.alpha_composite(im, ((cw - w) // 2, (ch - h) // 2))
    return out, w, h


def entries():
    out = []
    for f in sorted(os.listdir(SRC)):
        path = os.path.join(SRC, f)
        if f.startswith("type") and f[4:6].isdigit():
            out.append(("type%d" % int(f[4:6]), Image.open(path), BIG, True))
        elif f in FILES:
            name, cell, white = FILES[f]
            out.append((name, Image.open(path), cell, white))
        else:
            sys.exit("tools/atlas/%s: not a picture the atlas knows" % f)
    return out


def main():
    items = entries()
    # (rows of cells, the tallest first; a row only of cells as tall as its first)
    items.sort(key=lambda e: (-e[2][1], -e[2][0], e[0]))
    placed, x, y, rowH = [], 0, 0, 0
    for name, im, cell, white in items:
        cw, ch = cell
        if x > 0 and (x + cw > W or ch != rowH):
            x, y = 0, y + rowH
        if x == 0:
            rowH = ch
        placed.append((name, im, cell, white, x, y))
        x += cw
    H = y + rowH
    atlas = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    rects = {}
    for name, im, (cw, ch), white, x, y in placed:
        cell, w, h = fitted(im, (cw, ch), white)
        atlas.paste(cell, (x, y))
        rects[name] = (x, y, cw, ch, max(w, h), w, h)
    png = os.path.join(ROOT, "assets", "ui_atlas.png")
    atlas.save(png, optimize=True)
    lines = ["-- The atlas's map: made by tools/build_atlas.py from tools/atlas/ (run it again, don't edit this).",
             "-- name = { x, y, w, h, fill, pw, ph }: its cell in assets/ui_atlas.png (pixels), how many pixels the",
             "-- picture spans across its longer side, and its own width and height, centred in the cell.",
             "return {",
             '  file = "assets/ui_atlas.png", w = %d, h = %d,' % (W, H)]

    def order(n):
        for i, p in enumerate(("type",)):
            if n.startswith(p) and n[len(p):].isdigit():
                return (i, int(n[len(p):]), n)
        return (2, 0, n)

    for name in sorted(rects, key=order):
        lines.append("  %s = { %s }," % (name, ", ".join(str(v) for v in rects[name])))
    lines.append("}")
    with open(os.path.join(ROOT, "src", "ui_atlas.lua"), "w", newline="\n", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print("%s: %d x %d, %d pictures (%d KB)" % (png, W, H, len(rects), os.path.getsize(png) // 1024))


if __name__ == "__main__":
    main()

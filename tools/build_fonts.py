"""Makes WoobOS's typefaces (other than Inter) in assets/fonts/ from their sources: Google Fonts' copies.

Each family's variable font is cut into fixed weights LÖVE can load (it takes a variable font's default weight only):
Regular (400) and SemiBold (600), the weights WoobOS draws its text and its bold in. A static font is copied as it is.
Each family's licence (SIL Open Font License 1.1, OFL.txt) goes beside its files.
Galmuri11 (the Retro themes' pixel face) is made for WoobOS's text, see galmuri().

    python -m pip install fonttools
    python tools/build_fonts.py <dir>

<dir> holds the sources as https://github.com/google/fonts/tree/main/ofl keeps them, one folder each:
    dotgothic16/DotGothic16-Regular.ttf    dotgothic16/OFL.txt
    nunito/Nunito[wght].ttf                nunito/OFL.txt
    rubik/Rubik[wght].ttf                  rubik/OFL.txt
    lexend/Lexend[wght].ttf                lexend/OFL.txt
and, from https://github.com/quiple/galmuri (its release's zip):
    galmuri/Galmuri11.ttf                  galmuri/LICENSE.txt
(Lexend's licence reserves the name "RevReading Lexend" only; the others reserve none: the cut weights keep their
families' names.)
"""
import os
import shutil
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates
from fontTools.varLib import instancer

from build_battle_fonts import korean, letters

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "assets", "fonts")

# source folder -> (assets/fonts/<dir>, the file's name stem, source file, weights to cut or None: copied)
FAMILIES = [
    ("dotgothic16", "dotgothic16", "DotGothic16", "DotGothic16-Regular.ttf", None),
    ("nunito", "nunito", "Nunito", "Nunito[wght].ttf", {"Regular": 400, "SemiBold": 600}),
    ("rubik", "rubik", "Rubik", "Rubik[wght].ttf", {"Regular": 400, "SemiBold": 600}),
    ("lexend", "lexend", "Lexend", "Lexend[wght].ttf", {"Regular": 400, "SemiBold": 600}),
]

# what Galmuri11 keeps past build_battle_fonts.py's Latin, kana, JIS level 1's kanji and KS X 1001's Hangul: accented
# Latin to the end, Greek, Cyrillic, and the signs (money, letter-like, fractions, arrows, maths, shapes, symbols)
SIGNS = [(0x180, 0x250), (0x370, 0x530), (0x1E00, 0x1F00), (0x2010, 0x2300), (0x25A0, 0x2670)]
# its units: a dot is 100, its em 12 dots
EM = 1400        # the em here: 14 dots
THICKER = 12     # every stroke, on each side
BOLDER = 50      # the bold's upright strokes, and the room each letter takes


def dense(cp):
    """Hangul and kanji: drawn with a dot between two strokes, which thicker ones would close"""
    return 0x3130 <= cp < 0x3190 or 0x3400 <= cp < 0xA000 or 0xAC00 <= cp < 0xD7B0


def thicken(font, name, bolder):
    """every corner moved out along both its edges (the outlines are the dots' own: level and upright edges only)"""
    glyph, (room, _) = font["glyf"][name], font["hmtx"][name]
    if glyph.numberOfContours > 0:
        old, new, start = glyph.coordinates, [], 0
        for end in glyph.endPtsOfContours:
            ring = old[start:end + 1]
            for i, (x, y) in enumerate(ring):
                (px, py), (nx, ny) = ring[i - 1], ring[(i + 1) % len(ring)]
                # (filled on the right of the way round)
                for dx, dy in ((x - px, y - py), (nx - x, ny - y)):
                    if dx and dy:
                        sys.exit("%s: a slanted edge" % name)
                    if dx:
                        up = THICKER if dx > 0 else -THICKER
                    elif dy:
                        right = -THICKER if dy > 0 else THICKER + bolder
                new.append((x + right, y + up))
            start = end + 1
        glyph.coordinates = GlyphCoordinates(new)
        glyph.recalcBounds(font["glyf"])
    font["hmtx"][name] = (room + bolder if room else 0, getattr(glyph, "xMin", 0))


def galmuri(src):
    """Galmuri11 for text as small as WoobOS writes it: cut to the letters above, its strokes a quarter of a dot thicker
    (but Hangul's and the kanji's), the ellipsis on the baseline, its em 14 dots with Inter's ascent and line height: its
    letters are tall for their size, and so come out as wide as Rubik's and sit where they do. The SemiBold is the same
    drawing with upright strokes half a dot thicker again, without Hangul and kanji (they come from the Regular): in
    Galmuri11's own Bold 6, 8 and B are nearly the same picture."""
    dest = os.path.join(OUT, "galmuri")
    os.makedirs(dest, exist_ok=True)
    every = letters() | korean() | {cp for a, b in SIGNS for cp in range(a, b)}
    for weight, bolder in (("Regular", 0), ("SemiBold", BOLDER)):
        opts = subset.Options()
        opts.layout_features, opts.name_IDs, opts.notdef_outline, opts.hinting = [], ["*"], True, False
        font = subset.load_font(os.path.join(src, "galmuri", "Galmuri11.ttf"), opts)
        cut = subset.Subsetter(opts)
        cut.populate(unicodes={cp for cp in every if not (bolder and dense(cp))})
        cut.subset(font)
        for cp in (0x2025, 0x2026):
            dots = font["glyf"][font.getBestCmap()[cp]]
            dots.coordinates.translate((0, -dots.yMin))
        for name in {name for cp, name in font.getBestCmap().items() if not dense(cp)}:
            thicken(font, name, bolder)
        font["head"].unitsPerEm = EM
        line = font["hhea"]
        line.ascent, line.descent, line.lineGap = round(0.97 * EM), -round(0.24 * EM), 0
        for rec in font["name"].names:
            if rec.nameID in (1, 4, 6):
                rec.string = rec.toUnicode().replace("Regular", weight)
        subset.save_font(font, os.path.join(dest, "Galmuri11-%s.ttf" % weight), opts)
    shutil.copyfile(os.path.join(src, "galmuri", "LICENSE.txt"), os.path.join(dest, "OFL.txt"))
    print(dest, sorted(os.listdir(dest)))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = sys.argv[1]
    for folder, out, stem, file, weights in FAMILIES:
        dest = os.path.join(OUT, out)
        os.makedirs(dest, exist_ok=True)
        path = os.path.join(src, folder, file)
        if weights is None:
            shutil.copyfile(path, os.path.join(dest, "%s-Regular.ttf" % stem))
        else:
            for name, wght in weights.items():
                font = TTFont(path)
                try:
                    cut = instancer.instantiateVariableFont(font, {"wght": wght}, updateFontNames=True)
                except Exception:
                    cut = instancer.instantiateVariableFont(TTFont(path), {"wght": wght})
                cut.save(os.path.join(dest, "%s-%s.ttf" % (stem, name)))
        shutil.copyfile(os.path.join(src, folder, "OFL.txt"), os.path.join(dest, "OFL.txt"))
        print(dest, sorted(os.listdir(dest)))
    galmuri(src)


if __name__ == "__main__":
    main()

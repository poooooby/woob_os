"""Makes the touch battle panel's faces (assets/fonts: goldman, mplus, pressstart, denkichip,
blackhansans, galmuri; src/battle_words.lua).

    python -m pip install fonttools
    python tools/build_battle_fonts.py <dir>

<dir> holds the sources: Goldman-Bold.ttf, MPLUS1p-Black.ttf and PressStart2P-Regular.ttf (each with its OFL.txt, as
https://github.com/google/fonts/tree/main/ofl keeps them: goldman, mplus1p, pressstart2p) and x8y12pxDenkiChip.ttf
(https://github.com/hicchicc/x8y12pxDenkiChip, fonts/ttf_no-bitmap). Copied as they are, but M PLUS 1p: cut to Latin, kana,
full-width and JIS level 1's kanji, without its hinting (1.8 MB to 0.75). Press Start 2P reserves its name: never cut it.
Korean: BlackHanSans-Regular.ttf (google/fonts, blackhansans) and Galmuri11-Bold.ttf (https://github.com/quiple/galmuri,
its release's zip), both cut to Latin and KS X 1001's 2,350 syllables and jamo.
"""
import os
import shutil
import sys

from fontTools import subset

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "fonts")
COPIED = {"Goldman-Bold.ttf": "goldman", "PressStart2P-Regular.ttf": "pressstart", "x8y12pxDenkiChip.ttf": "denkichip"}


def letters():
    cps = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | set(range(0x3000, 0x3100)) | set(range(0xFF00, 0xFFF0))
    cps |= {0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x2013, 0x2014, 0x2605, 0x2190, 0x2192, 0x25B6, 0x2116}
    for a in range(0xB0, 0xD0):
        for b in range(0xA1, 0xFF):
            try:
                cps.add(ord(bytes([a, b]).decode("euc_jp")))
            except UnicodeDecodeError:
                pass
    return cps


def korean():
    cps = set(range(0x20, 0x7F)) | set(range(0xA0, 0x100)) | {0x2018, 0x2019, 0x201C, 0x201D, 0x2026}
    for a in list(range(0xB0, 0xC9)) + [0xA4]:
        for b in range(0xA1, 0xFF):
            try:
                cps.add(ord(bytes([a, b]).decode("euc_kr")))
            except UnicodeDecodeError:
                pass
    return cps


def cut_to(src, name, folder, cps, opts):
    font = subset.load_font(os.path.join(src, name), opts)
    cut = subset.Subsetter(opts)
    cut.populate(unicodes=cps)
    cut.subset(font)
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    subset.save_font(font, os.path.join(OUT, folder, name), opts)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = sys.argv[1]
    for name, folder in COPIED.items():
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
        shutil.copyfile(os.path.join(src, name), os.path.join(OUT, folder, name))
    opts = subset.Options()
    opts.layout_features, opts.name_IDs, opts.notdef_outline, opts.hinting = [], ["*"], True, False
    cut_to(src, "MPLUS1p-Black.ttf", "mplus", letters(), opts)
    cut_to(src, "BlackHanSans-Regular.ttf", "blackhansans", korean(), opts)
    cut_to(src, "Galmuri11-Bold.ttf", "galmuri", korean(), opts)


if __name__ == "__main__":
    main()

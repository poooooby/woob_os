"""Makes WoobOS's typefaces (other than Inter) in assets/fonts/ from their sources: Google Fonts' copies.

Each family's variable font is cut into fixed weights LÖVE can load (it takes a variable font's default weight only):
Regular (400) and SemiBold (600), the weights WoobOS draws its text and its bold in. A static font is copied as it is.
Each family's licence (SIL Open Font License 1.1, OFL.txt) goes beside its files.

    python -m pip install fonttools
    python tools/build_fonts.py <dir>

<dir> holds the sources as https://github.com/google/fonts/tree/main/ofl keeps them, one folder each:
    pixelifysans/PixelifySans[wght].ttf    pixelifysans/OFL.txt
    dotgothic16/DotGothic16-Regular.ttf    dotgothic16/OFL.txt
    nunito/Nunito[wght].ttf                nunito/OFL.txt
    rubik/Rubik[wght].ttf                  rubik/OFL.txt
    lexend/Lexend[wght].ttf                lexend/OFL.txt
(Lexend's licence reserves the name "RevReading Lexend" only; the others reserve none: the cut weights keep their
families' names.)
"""
import os
import shutil
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "assets", "fonts")

# source folder -> (assets/fonts/<dir>, the file's name stem, source file, weights to cut or None: copied)
FAMILIES = [
    ("pixelifysans", "pixelify", "PixelifySans", "PixelifySans[wght].ttf", {"Regular": 400, "SemiBold": 600}),
    ("dotgothic16", "dotgothic16", "DotGothic16", "DotGothic16-Regular.ttf", None),
    ("nunito", "nunito", "Nunito", "Nunito[wght].ttf", {"Regular": 400, "SemiBold": 600}),
    ("rubik", "rubik", "Rubik", "Rubik[wght].ttf", {"Regular": 400, "SemiBold": 600}),
    ("lexend", "lexend", "Lexend", "Lexend[wght].ttf", {"Regular": 400, "SemiBold": 600}),
]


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


if __name__ == "__main__":
    main()

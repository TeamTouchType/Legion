"""Give legion/assets/fonts/LegionSymbols-Regular.ttf vertical metrics no taller than any face that falls
back to it (UI redesign, 5 Dec 2026: EB Garamond, Cormorant Garamond and Cinzel joined Alegreya Sans), so
the symbol fallback adds glyphs without making a line or Font.get_ascent() taller.
Usage: uv run --no-project --with fonttools python -I tools/fonts/fit_symbol_metrics.py"""
import os
import sys
from fontTools.ttLib import TTFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "legion", "assets", "fonts")
SYM = os.path.join(ROOT, "LegionSymbols-Regular.ttf")
BASES = ["EBGaramond-Variable.ttf", "EBGaramond-Italic-Variable.ttf", "CormorantGaramond-Variable.ttf",
         "CormorantGaramond-Italic-Variable.ttf", "Cinzel-Variable.ttf", "AlegreyaSans-Regular.ttf"]


def metrics(f: TTFont) -> tuple[float, float]:
    """(ascent, descent) as fractions of the em, the larger of hhea and the typo / win values FreeType may use."""
    upm = f["head"].unitsPerEm
    h = f["hhea"]
    o = f["OS/2"]
    use_typo = bool(o.fsSelection & (1 << 7))
    asc = o.sTypoAscender if use_typo else h.ascent
    desc = -o.sTypoDescender if use_typo else -h.descent
    return asc / upm, desc / upm


def main() -> int:
    sym = TTFont(SYM)
    upm = sym["head"].unitsPerEm
    asc = min(metrics(TTFont(os.path.join(ROOT, b)))[0] for b in BASES)
    desc = min(metrics(TTFont(os.path.join(ROOT, b)))[1] for b in BASES)
    a, d = int(asc * upm) - 1, int(desc * upm) - 1
    sym["hhea"].ascent, sym["hhea"].descent, sym["hhea"].lineGap = a, -d, 0
    o = sym["OS/2"]
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = a, -d, 0
    o.usWinAscent, o.usWinDescent = a, d
    o.fsSelection |= 1 << 7
    sym.save(SYM)
    print("LegionSymbols asc/desc", a, -d, "upm", upm)
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""fontcheck.py -- fail when the render embeds a font outside the design spec.

Typst falls back silently when a requested family is missing or a glyph is not
covered: it then scans the whole system font book and prefers, among covering
faces, the one with the shortest family name. A missing CJK face in a text()
call can therefore end up as an unrelated system font (e.g. MiSans) with the
requested weight silently dropped -- the PDF still compiles without a warning.

This check turns that silent drift into a hard failure: every embedded font
must belong to one of the families declared in config.toml [fonts], or to the
math/symbol faces Typst ships internally.

Usage: python3 tools/fontcheck.py [PDF] [CONFIG]
Exit codes: 0 = every embedded font is expected, 1 = unexpected font.
"""

from __future__ import annotations

import re
import sys
import tomllib
from pathlib import Path

# Typst 内部按字形挑选的数学/符号字面，不属于 config.toml 的设计配置。
BUILTIN = ("NewCMMath", "LibertinusSerif")


def norm(name: str) -> str:
    """Normalise a font name so 'Source Han Sans SC' == 'SourceHanSansSC'."""
    return re.sub(r"[\s_-]", "", name).lower()


def embedded(pdf: bytes) -> list[str]:
    """BaseFont names, without the subset tag and the /Identity-H suffix."""
    names = set()
    for m in re.finditer(rb"/BaseFont\s*/([^\s/>\]]+)", pdf):
        name = m.group(1).decode("latin-1")
        name = name.split("+")[-1]
        name = name.removesuffix("-Identity-H")
        names.add(name)
    return sorted(names)


def main(argv: list[str]) -> int:
    pdf_path = Path(argv[0] if len(argv) > 0 else "build/main.pdf")
    cfg_path = Path(argv[1] if len(argv) > 1 else "config.toml")

    conf = tomllib.loads(cfg_path.read_text(encoding="utf-8"))
    allowed = [norm(v) for v in conf["fonts"].values()] + [norm(n) for n in BUILTIN]

    fonts = embedded(pdf_path.read_bytes())
    if not fonts:
        print(f"FAIL: no embedded font found in {pdf_path}")
        return 1

    unexpected = []
    print(f"fontcheck: {len(fonts)} embedded faces, expected families: "
          + ", ".join(sorted({v for v in conf['fonts'].values()})) + ", "
          + ", ".join(BUILTIN))
    for font in fonts:
        n = norm(font)
        if any(n.startswith(a) for a in allowed):
            print(f"  ok    {font}")
        else:
            unexpected.append(font)
            print(f"  EXTRA {font}")

    if unexpected:
        print()
        print("FAIL: unexpected embedded font(s): " + ", ".join(unexpected))
        print("      a font outside config.toml [fonts] means a fallback: some text()")
        print("      asked for a family without that glyph. Check the font lists.")
        return 1
    print("OK  (no font fallback)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

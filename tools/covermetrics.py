#!/usr/bin/env python3
"""covermetrics.py — 量出封面/扉页每一块文字的字面（ink）横坐标。

为什么要单独量：封面的横向度量（字距、间隙、光学对齐）都以“字号倍数”写进
config.toml，改完只有两个办法确认结果——盯着 PDF 看，或者量出来。这个脚本做
后者：把前几页栅格化，逐行找字面像素，按块报告 x 区间、宽度、以及左边缘相对
版心线（[components.cover] margin）的偏差。

    python3 tools/covermetrics.py build/main.pdf
    python3 tools/covermetrics.py build/main.pdf --margin 24 --dpi 600
    python3 tools/covermetrics.py books/methods/vol1/main.pdf --config books/.../config.toml

报告的读法：
  · 封面是左对齐，除“系列行”与“版次胶囊”两行（它们的文字在色条与内边距之后）
    以外，各块的 Δ 都应当在 0 附近；Δ 是正数表示字面在版心线右侧。
  · 扉页是居中，脚本自动认出居中页，改报 Δcx（字面中心 − 页宽/2）。
  · 块的顺序即版面上的顺序。字面不等于字身框：汉字字面比字身框窄一点，大字号
    的那几行 Δ 略大是正常的，关键是各块彼此一致。

这是量具，不是检查：偏差大也不会 FAIL（视觉回归由 tools/verify.sh 负责）。
退出码 0 = 量完，2 = 环境或参数问题。
"""

from __future__ import annotations

import argparse
import os
import sys
import tempfile

_TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if _TOOLS_DIR not in sys.path:
    sys.path.insert(0, _TOOLS_DIR)
import png  # noqa: E402  (sibling module)
import pixdiff  # noqa: E402  (reuse poppler discovery/rendering)

MIN_ROWS = 4          # 少于 4 行像素的块（装饰细线之类）不报
INK_FRACTION = 0.5    # 阈值取“背景 ↔ 墨色”的中点
EDGE = 2              # 页面最外 2px 可能是 PDF 纸边抗锯齿，不参与测量
CENTER_TOL = 1.0      # 所有块的中心都离页宽/2 不到这么多 mm → 判为居中页


def parse_pages(spec: str) -> list[int]:
    pages: list[int] = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            first, last = part.split("-", 1)
            pages.extend(range(int(first), int(last) + 1))
        else:
            pages.append(int(part))
    if not pages:
        raise ValueError("empty --pages")
    return pages


def config_margin(path: str | None) -> float | None:
    """读 config.toml 的 [components.cover] margin（mm）；读不到就返回 None。"""
    if not path:
        return None
    try:
        import tomllib
    except ModuleNotFoundError:  # Python < 3.11
        return None
    try:
        with open(path, "rb") as fh:
            return float(tomllib.load(fh)["components"]["cover"]["margin"])
    except (OSError, KeyError, ValueError, TypeError):
        return None


def _threshold(background: int, light_ink: bool) -> int:
    """背景与墨色之间的中点：封面是浅字压深底，扉页是深字压白底。"""
    if light_ink:
        return int(round(background + (255 - background) * INK_FRACTION))
    return int(round(background * (1 - INK_FRACTION)))


def measure(png_path: str) -> tuple[int, list[list[int]]]:
    """返回 (页宽 px, [[y0, y1, x0, x1]] px)。坐标是包含两端的像素下标。"""
    im = png.load(png_path)
    w, h, c = im.width, im.height, im.channels
    px = im.pixels()
    stride = w * c

    # 背景：左上角 8×8 里最常见的红通道值（远离版心和底纹）。
    samples = [px[y * stride + x * c]
               for y in range(0, min(h, 8)) for x in range(0, min(w, 8))]
    background = max(set(samples), key=samples.count) if samples else px[0]
    light_ink = background < 128
    threshold = _threshold(background, light_ink)
    table = bytes(1 if (i > threshold if light_ink else i < threshold) else 0
                  for i in range(256))

    rows = []
    for y in range(h):
        block = px[y * stride + EDGE * c:(y + 1) * stride - EDGE * c:c]
        bits = block.translate(table)
        first = bits.find(b"\x01")
        if first < 0:
            continue
        rows.append((y, first + EDGE, bits.rfind(b"\x01") + EDGE))

    bands: list[list[int]] = []
    cur = None
    for y, x0, x1 in rows:
        if cur and y == cur[1] + 1:
            cur = [cur[0], y, min(cur[2], x0), max(cur[3], x1)]
        else:
            if cur:
                bands.append(cur)
            cur = [y, y, x0, x1]
    if cur:
        bands.append(cur)
    return w, [b for b in bands if b[1] - b[0] >= MIN_ROWS]


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        description="量出封面/扉页各块文字的字面横坐标（只报告，不判定）。")
    ap.add_argument("pdf", help="要测量的 PDF")
    ap.add_argument("--pages", default="1-3", metavar="SPEC",
                    help="页码，逗号分隔或区间，如 1-3（默认 1-3：封面、空白页、扉页）")
    ap.add_argument("--dpi", type=int, default=600, help="栅格化 dpi（默认 600）")
    ap.add_argument("--margin", type=float, default=None, metavar="MM",
                    help="版心线 mm；默认读 --config 的 [components.cover] margin，读不到用 24")
    ap.add_argument("--config", default=None, metavar="PATH",
                    help="config.toml 路径（默认：本包根目录的 config.toml）")
    ap.add_argument("--pdftoppm", default=None, metavar="PATH",
                    help="pdftoppm 可执行文件（默认：PATH 或本机 Nix 路径）")
    args = ap.parse_args(argv)

    if not os.path.isfile(args.pdf):
        print(f"covermetrics: no such file: {args.pdf}", file=sys.stderr)
        return 2

    config = args.config or os.path.join(os.path.dirname(_TOOLS_DIR), "config.toml")
    margin = args.margin if args.margin is not None else config_margin(config)
    if margin is None:
        margin, source = 24.0, "默认值"
    else:
        source = f"{os.path.basename(config)} [components.cover] margin" \
            if args.margin is None else "--margin"

    try:
        pages = parse_pages(args.pages)
    except ValueError as exc:
        print(f"covermetrics: bad --pages: {exc}", file=sys.stderr)
        return 2

    try:
        pdftoppm = pixdiff._resolve_tool(
            args.pdftoppm, pixdiff.DEFAULT_PDFTOPPM, "pdftoppm")
    except RuntimeError as exc:
        print(f"covermetrics: {exc}", file=sys.stderr)
        return 2

    print(f"covermetrics — {args.pdf}")
    print(f"  {args.dpi} dpi；版心线 margin = {margin:g} mm（{source}）")

    with tempfile.TemporaryDirectory(prefix="covermetrics.") as tmp:
        first, last = min(pages), max(pages)
        try:
            pixdiff._render_chunk(pdftoppm, args.pdf, tmp, "page", args.dpi, first, last)
            rendered = pixdiff._collect_pngs(tmp, "page", first, last)
        except RuntimeError as exc:
            print(f"covermetrics: {exc}", file=sys.stderr)
            return 2

        for page in pages:
            width_px, bands = measure(rendered[page])
            per_mm = 25.4 / args.dpi
            width_mm = width_px * per_mm
            centers = [(b[2] + b[3]) / 2 * per_mm for b in bands]
            # 多数块的中心落在页宽/2 附近就判为居中页；剩下那几块正是要看的偏差。
            near = sum(1 for c in centers if abs(c - width_mm / 2) < CENTER_TOL)
            centered = bool(bands) and near * 2 >= len(bands)
            print(f"\npage {page}   页宽 {width_mm:.2f} mm，中心 {width_mm / 2:.2f} mm"
                  + ("（居中页）" if centered else ""))
            if not bands:
                print("  （没有字面像素）")
                continue
            if centered:
                print("  #    y 区间 mm       x 区间 mm           宽 mm   Δcx mm")
            else:
                print("  #    y 区间 mm       x 区间 mm           宽 mm    Δ mm")
            for i, (y0, y1, x0, x1) in enumerate(bands, 1):
                left, right = x0 * per_mm, x1 * per_mm
                if centered:
                    tail = f"{(left + right) / 2 - width_mm / 2:+7.2f}"
                else:
                    tail = f"{left - margin:+7.2f}"
                print(f"  {i:<3} {y0 * per_mm:6.2f}..{y1 * per_mm:6.2f}   "
                      f"{left:7.2f}..{right:7.2f}   {right - left:6.2f}  {tail}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

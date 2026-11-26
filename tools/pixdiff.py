#!/usr/bin/env python3
"""pixdiff -- rigorous pixel-level visual regression for PDF pairs.

Renders two PDFs with poppler's ``pdftoppm`` at the same DPI and compares the
result page by page:

* page count and (raster + PDF) page sizes -- hard failures
* differing-pixel fraction (any channel delta > ``--max-delta``), maximum
  channel delta, mean channel delta and the bounding box of differing pixels
* pdftotext comparison with per-page whitespace normalisation -- hard failure

Only the Python 3 standard library is used; the PNG files produced by
pdftoppm are decoded by the sibling ``png.py`` module.

Exit codes
----------
0   PASS
1   FAIL, or the harness itself could not run (bad input, missing tool, ...)
"""

from __future__ import annotations

import argparse
import datetime
import difflib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor, as_completed

# Make "import png" work both when run as a script and inside worker children.
_TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if _TOOLS_DIR not in sys.path:
    sys.path.insert(0, _TOOLS_DIR)
import png  # noqa: E402  (sibling module)

DEFAULT_PDFTOPPM = ("/nix/store/q0ld5mmjh89nar306jb0izrcf8phy5v9-"
                    "poppler-utils-26.10.0/bin/pdftoppm")
REPORT_JSON = "report.json"
REPORT_MD = "summary.md"
_SUBPROCESS_ENV = {**os.environ, "LC_ALL": "C", "LANG": "C"}


# ---------------------------------------------------------------------------
# Tool discovery
# ---------------------------------------------------------------------------

def _is_executable(path):
    return bool(path) and os.path.isfile(path) and os.access(path, os.X_OK)


def _sibling(path, name):
    if not path:
        return None
    candidate = os.path.join(os.path.dirname(os.path.abspath(path)), name)
    return candidate if _is_executable(candidate) else None


def _resolve_tool(explicit, default, name):
    if explicit:
        if not _is_executable(explicit):
            raise RuntimeError(f"--{name} does not point at an executable: {explicit}")
        return os.path.abspath(explicit)
    for candidate in (default, shutil.which(name)):
        if _is_executable(candidate):
            return os.path.abspath(candidate)
    raise RuntimeError(
        f"{name} not found (tried {default!r} and PATH); pass --{name} PATH")


def _resolve_tools(args):
    pdftoppm = _resolve_tool(args.pdftoppm, DEFAULT_PDFTOPPM, "pdftoppm")
    pdftotext = args.pdftotext or _sibling(pdftoppm, "pdftotext") or shutil.which("pdftotext")
    if not _is_executable(pdftotext):
        raise RuntimeError(
            f"pdftotext not found (looked next to {pdftoppm} and in PATH); "
            "pass --pdftotext PATH")
    pdfinfo = args.pdfinfo or _sibling(pdftoppm, "pdfinfo") or shutil.which("pdfinfo")
    if not _is_executable(pdfinfo):
        pdfinfo = None  # optional: page count/size then comes from rendering
    return {"pdftoppm": pdftoppm, "pdftotext": pdftotext, "pdfinfo": pdfinfo}


# ---------------------------------------------------------------------------
# poppler wrappers
# ---------------------------------------------------------------------------

def _run(cmd):
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          env=_SUBPROCESS_ENV)
    if proc.returncode != 0:
        stderr = proc.stderr.decode("utf-8", "replace").strip()
        raise RuntimeError(f"{os.path.basename(cmd[0])} failed (exit "
                           f"{proc.returncode}): {stderr[:800]}")
    return proc


def read_pdf_info(pdf_path, pdfinfo):
    """Return ``(page_count, [(page, width_pt, height_pt), ...])`` or None."""
    if not pdfinfo:
        return None
    proc = _run([pdfinfo, "-f", "1", "-l", "999999", pdf_path])
    text = proc.stdout.decode("utf-8", "replace")
    pages = None
    sizes = []
    for line in text.splitlines():
        m = re.match(r"^Pages:\s+(\d+)\s*$", line)
        if m:
            pages = int(m.group(1))
            continue
        m = re.match(r"^Page\s+(\d+) size:\s+([0-9.]+) x ([0-9.]+) pts", line)
        if m:
            sizes.append((int(m.group(1)), float(m.group(2)), float(m.group(3))))
    if pages is None:
        raise RuntimeError(f"pdfinfo: could not read page count for {pdf_path}")
    sizes.sort()
    return pages, sizes


def _split_pages(npages, nchunks):
    nchunks = min(npages, max(1, nchunks))
    base, rem = divmod(npages, nchunks)
    ranges = []
    first = 1
    for i in range(nchunks):
        size = base + (1 if i < rem else 0)
        ranges.append((first, first + size - 1))
        first += size
    return ranges


def _render_chunk(pdftoppm, pdf_path, outdir, prefix, dpi, first, last):
    cmd = [pdftoppm, "-png", "-r", str(dpi), "-f", str(first), "-l", str(last),
           pdf_path, os.path.join(outdir, prefix)]
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          env=_SUBPROCESS_ENV)
    if proc.returncode != 0:
        stderr = proc.stderr.decode("utf-8", "replace").strip()
        raise RuntimeError(f"pdftoppm failed (pages {first}-{last} of "
                           f"{pdf_path}): {stderr[:800]}")


def _collect_pngs(outdir, prefix, first, last):
    found = {}
    base = os.path.basename(prefix)
    for name in os.listdir(outdir):
        if not (name.startswith(base + "-") and name.endswith(".png")):
            continue
        number = name[len(base) + 1:-4]
        if number.isdigit():
            found[int(number)] = os.path.join(outdir, name)
    missing = [p for p in range(first, last + 1) if p not in found]
    if missing:
        raise RuntimeError(f"pdftoppm did not render page(s) {missing}")
    return found


def render_pdfs(ref_pdf, new_pdf, ref_pages, new_pages, outdir, dpi, pdftoppm,
                jobs):
    """Render both PDFs (optionally in parallel chunks) -> {page: path} maps."""
    plan = []
    for side, pdf_path, npages in (("ref", ref_pdf, ref_pages),
                                   ("new", new_pdf, new_pages)):
        nchunks = max(1, jobs // 2) if jobs > 1 else 1
        for idx, (first, last) in enumerate(_split_pages(npages, nchunks)):
            plan.append({"side": side, "prefix": f"{side}-c{idx}",
                         "first": first, "last": last, "pdf": pdf_path})
    errors = []
    with ThreadPoolExecutor(max_workers=min(jobs, len(plan))) as pool:
        futures = [pool.submit(_render_chunk, pdftoppm, t["pdf"], outdir,
                               t["prefix"], dpi, t["first"], t["last"])
                   for t in plan]
        for future in as_completed(futures):
            try:
                future.result()
            except Exception as exc:  # keep collecting, report all failures
                errors.append(str(exc))
    if errors:
        raise RuntimeError("rendering failed: " + " | ".join(errors[:3]))
    maps = {"ref": {}, "new": {}}
    for task in plan:
        maps[task["side"]].update(
            _collect_pngs(outdir, task["prefix"], task["first"], task["last"]))
    return maps["ref"], maps["new"]


def render_all(pdf_path, outdir, prefix, dpi, pdftoppm):
    """Fallback used when pdfinfo is unavailable: render everything, count pages."""
    _render_chunk(pdftoppm, pdf_path, outdir, prefix, dpi, 1, 999999)
    rendered = {}
    base = os.path.basename(prefix)
    for name in os.listdir(outdir):
        if name.startswith(base + "-") and name.endswith(".png"):
            number = name[len(base) + 1:-4]
            if number.isdigit():
                rendered[int(number)] = os.path.join(outdir, name)
    if not rendered:
        raise RuntimeError(f"pdftoppm produced no pages for {pdf_path}")
    return rendered


def extract_text_pages(pdf_path, pdftotext):
    """pdftotext -> list of per-page texts, whitespace-normalised."""
    proc = _run([pdftotext, "-enc", "UTF-8", "-q", pdf_path, "-"])
    pages = proc.stdout.decode("utf-8", "replace").split("\f")
    while pages and not pages[-1].strip():
        pages.pop()
    return [" ".join(page.split()) for page in pages]


# ---------------------------------------------------------------------------
# Pixel comparison
# ---------------------------------------------------------------------------

_MASK_CACHE = {}
_KEEP_CACHE = {}


def _keep_mask(nbytes):
    """Integer mask keeping exactly ``nbytes`` bytes (cached)."""
    mask = _KEEP_CACHE.get(nbytes)
    if mask is None:
        _KEEP_CACHE[nbytes] = mask = (1 << (8 * nbytes)) - 1
    return mask


def _swar_masks(nbytes):
    """Guard/lane masks for 16-bit-lane SWAR byte arithmetic (cached)."""
    masks = _MASK_CACHE.get(nbytes)
    if masks is None:
        guard = int.from_bytes(b"\x01\x00" * nbytes, "big")
        lane = guard - (guard >> 8)  # 0x00FF in every 16-bit lane
        _MASK_CACHE[nbytes] = masks = (guard, lane)
    return masks


def _absdiff_bytes(a, b):
    """Per-byte absolute differences of two equal-length byte strings.

    Implemented with big-int SWAR: each byte is expanded into its own 16-bit
    lane, so a lane-wise unsigned subtraction never borrows across lanes.
    ~15 C-level big-int operations instead of a per-byte Python loop.
    """
    n = len(a)
    guard, lane = _swar_masks(n)
    ea = bytearray(2 * n)
    ea[1::2] = a
    eb = bytearray(2 * n)
    eb[1::2] = b
    sa = int.from_bytes(ea, "big")
    sb = int.from_bytes(eb, "big")
    s1 = sa + guard - sb            # lane = 256 + a - b   (1..511)
    s2 = sb + guard - sa            # lane = 256 + b - a
    g1 = s1 & guard                 # guard bit set iff a >= b
    mask_a = g1 - (g1 >> 8)         # 0x00FF in lanes where a >= b
    diff = (s1 & lane & mask_a) | (s2 & lane & (lane ^ mask_a))
    return bytes(diff.to_bytes(2 * n, "big")[1::2])


def _threshold_table(max_delta):
    return bytes(1 if value > max_delta else 0 for value in range(256))


def _zero_metrics(width, height, channels):
    return {"differing_pixels": 0, "total_pixels": width * height,
            "frac": 0.0, "max_delta": 0, "mean_delta": 0.0, "bbox": None}


def diff_images(ref_img, new_img, max_delta):
    """Compare two decoded PNGs of identical geometry; return page metrics."""
    width, height, channels = ref_img.width, ref_img.height, ref_img.channels
    stride = width * channels
    total_pixels = width * height
    ref_pixels = ref_img.pixels()
    new_pixels = new_img.pixels()
    table = _threshold_table(max_delta)
    diff_pixels = 0
    total_delta = 0
    max_seen = 0
    x0, y0, x1, y1 = width, height, -1, -1
    for y in range(height):
        offset = y * stride
        row_a = ref_pixels[offset:offset + stride]
        row_b = new_pixels[offset:offset + stride]
        if row_a == row_b:
            continue
        deltas = _absdiff_bytes(row_a, row_b)
        row_max = max(deltas)
        if row_max > max_seen:
            max_seen = row_max
        total_delta += sum(deltas)
        marked = deltas.translate(table)  # 1 per channel whose delta > threshold
        if b"\x01" not in marked:
            continue
        marked_int = int.from_bytes(marked, "big")
        if channels == 1:
            per_pixel = marked
        else:
            grouped = marked_int
            keep = _keep_mask(stride)
            for shift in range(1, channels):
                grouped |= (marked_int << (8 * shift)) & keep
            per_pixel = grouped.to_bytes(stride, "big")[::channels]
        count = per_pixel.count(b"\x01")
        if not count:
            continue
        diff_pixels += count
        first = per_pixel.find(b"\x01")
        last = per_pixel.rfind(b"\x01")
        if first < x0:
            x0 = first
        if last + 1 > x1:
            x1 = last + 1
        if y < y0:
            y0 = y
        y1 = y + 1
    return {"differing_pixels": diff_pixels, "total_pixels": total_pixels,
            "frac": diff_pixels / total_pixels if total_pixels else 0.0,
            "max_delta": max_seen,
            "mean_delta": (total_delta / (total_pixels * channels)
                           if total_pixels else 0.0),
            "bbox": None if x1 < 0 else [x0, y0, x1, y1]}


# ---------------------------------------------------------------------------
# Text comparison
# ---------------------------------------------------------------------------

def _clip(text, limit=220):
    text = text.strip()
    return text if len(text) <= limit else text[:limit - 1] + "\u2026"


def _word_context(ref_page, new_page, before=12, after=20):
    ref_words = ref_page.split()
    new_words = new_page.split()
    matcher = difflib.SequenceMatcher(None, ref_words, new_words, autojunk=False)
    for tag, i1, i2, j1, j2 in matcher.get_opcodes():
        if tag == "equal":
            continue
        start = max(0, min(i1, j1) - before)
        ref_slice = " ".join(ref_words[start:i2 + after])
        new_slice = " ".join(new_words[max(0, j1 - before):j2 + after])
        return {"ref": _clip(ref_slice), "new": _clip(new_slice),
                "opcode": tag}
    return None


def compare_texts(ref_pages, new_pages):
    diff_pages = []
    first_diff = None
    context = None
    for index, (ref_page, new_page) in enumerate(zip(ref_pages, new_pages)):
        if ref_page != new_page:
            diff_pages.append(index + 1)
            if first_diff is None:
                first_diff = index + 1
                context = _word_context(ref_page, new_page)
    equal = not diff_pages and len(ref_pages) == len(new_pages)
    return {"equal": equal, "page_count": {"ref": len(ref_pages),
                                           "new": len(new_pages)},
            "first_diff_page": first_diff, "diff_pages": diff_pages,
            "context": context}


# ---------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------

def _format_bbox(bbox):
    if not bbox:
        return "-"
    x0, y0, x1, y1 = bbox
    return f"{x0},{y0}..{x1},{y1}"


def _format_frac(frac):
    if frac is None:
        return "n/a"
    return f"{frac:.3e}"


def _build_summary_markdown(report):
    verdict = report["verdict"]
    lines = [f"# pixdiff report -- {verdict}", ""]
    lines.append(f"- **ref**: `{report['ref']}`")
    lines.append(f"- **new**: `{report['new']}`")
    lines.append(f"- **dpi**: {report['dpi']}")
    thresholds = report["thresholds"]
    lines.append(f"- **thresholds**: any channel delta > {thresholds['max_delta']}; "
                 f"page fails when differing-pixel fraction > {thresholds['tol_frac']:.2e}")
    lines.append(f"- **page count**: ref={report['page_count']['ref']}, "
                 f"new={report['page_count']['new']}")
    text = report["text"]
    if not text.get("available"):
        lines.append("- **text**: not compared (pdftotext unavailable)")
    elif text.get("equal") is None:
        lines.append("- **text**: not compared (aborted before text extraction)")
    elif text["equal"]:
        lines.append(f"- **text**: identical ({text['page_count']['ref']} pages, "
                     "pdftotext + whitespace normalisation)")
    else:
        pages = ", ".join(str(p) for p in text["diff_pages"][:20])
        more = "" if len(text["diff_pages"]) <= 20 else " ..."
        lines.append(f"- **text**: DIFFERS (first page {text['first_diff_page']}; "
                     f"pages {pages}{more})")
    sizes = report.get("pdf_page_sizes")
    if sizes and not sizes["match"]:
        lines.append(f"- **pdf page sizes**: differ on page(s) "
                     f"{', '.join(map(str, sizes['mismatched_pages'][:20]))}")
    lines.append(f"- **tools**: pdftoppm=`{report['tools']['pdftoppm']}`, "
                 f"pdftotext=`{report['tools']['pdftotext']}`, "
                 f"pdfinfo=`{report['tools']['pdfinfo']}`")
    lines.append(f"- **generated**: {report['generated_at']} "
                 f"(python {report['python']}, {report['elapsed_s']:.2f}s)")
    lines.append("")
    lines.append("## Differences")
    lines.append("")
    if report.get("missing_pages"):
        lines.append(f"- pages missing from new: {report['missing_pages'][:50]}")
    if report.get("extra_pages"):
        lines.append(f"- pages only in new: {report['extra_pages'][:50]}")
    if report.get("missing_pages") or report.get("extra_pages"):
        lines.append("")
    interesting = [p for p in report["pages"]
                   if p.get("status") != "ok" or (p.get("frac") or 0) > 0
                   or (p.get("max_delta") or 0) > 0]
    if not report["pages"]:
        lines.append("No pages were compared (the run aborted before "
                     "rendering; see the verdict reasons below).")
    elif not interesting:
        lines.append("No page had any differing pixel; every rendered page is "
                     "pixel-identical (methods: "
                     + ", ".join(sorted({p.get("method") or "n/a"
                                         for p in report["pages"]})) + ").")
    else:
        lines.append("| page | ref size | new size | frac | max delta | bbox | method |")
        lines.append("| ---: | :--- | :--- | ---: | ---: | :--- | :--- |")
        for page in interesting:
            lines.append(
                f"| {page['page']} | {page['ref_size'][0]}x{page['ref_size'][1]} "
                f"| {page['new_size'][0]}x{page['new_size'][1]} "
                f"| {_format_frac(page.get('frac'))} "
                f"| {page.get('max_delta') if page.get('max_delta') is not None else 'n/a'} "
                f"| {_format_bbox(page.get('bbox'))} "
                f"| {page.get('method') or page.get('status')} |")
    if not text.get("equal", True) and text.get("context"):
        lines.append("")
        lines.append(f"### Text context (page {text['first_diff_page']})")
        lines.append("")
        lines.append(f"- ref: `{text['context']['ref']}`")
        lines.append(f"- new: `{text['context']['new']}`")
    lines.append("")
    lines.append("## Verdict")
    lines.append("")
    if verdict == "PASS":
        lines.append("**PASS** -- every page count, page size, text page and "
                     "rasterised pixel matched within the configured tolerance.")
    else:
        lines.append("**FAIL**")
        for reason in report["reasons"]:
            lines.append(f"- {reason}")
    lines.append("")
    lines.append("> Equality is established on the rendered raster: identical "
                 "PNG payloads (or, after decoding, identical pixels). This "
                 "catches every layout/typography change, but not PDF-internal "
                 "changes that do not alter the raster (object structure, "
                 "compression, metadata).")
    return "\n".join(lines) + "\n"


def write_report(report, report_dir):
    os.makedirs(report_dir, exist_ok=True)
    json_path = os.path.join(report_dir, REPORT_JSON)
    md_path = os.path.join(report_dir, REPORT_MD)
    with open(json_path, "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    with open(md_path, "w", encoding="utf-8") as handle:
        handle.write(_build_summary_markdown(report))
    return json_path, md_path


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

def _parse_args(argv):
    parser = argparse.ArgumentParser(
        prog="pixdiff",
        description="Pixel-level visual regression between two PDFs "
                    "(stdlib only).")
    parser.add_argument("--ref", required=True, metavar="REF.pdf",
                        help="reference (golden) PDF")
    parser.add_argument("--new", required=True, metavar="NEW.pdf",
                        help="candidate PDF")
    parser.add_argument("--dpi", type=int, default=150,
                        help="rasterisation resolution (default: 150)")
    parser.add_argument("--report", metavar="DIR", default=None,
                        help="write report.json and summary.md into DIR")
    parser.add_argument("--tol-frac", type=float, default=5e-4, metavar="F",
                        help="maximum differing-pixel fraction per page "
                             "(default: 5e-4)")
    parser.add_argument("--max-delta", type=int, default=8, metavar="N",
                        help="a channel counts as different only when its "
                             "absolute delta exceeds N (default: 8)")
    parser.add_argument("--pdftoppm", default=None, metavar="PATH",
                        help="pdftoppm executable (default: pinned poppler path)")
    parser.add_argument("--pdftotext", default=None, metavar="PATH",
                        help="pdftotext executable (default: next to pdftoppm)")
    parser.add_argument("--pdfinfo", default=None, metavar="PATH",
                        help="pdfinfo executable (default: next to pdftoppm)")
    parser.add_argument("--jobs", type=int, default=0,
                        help="parallel render workers (0 = number of CPUs)")
    args = parser.parse_args(argv)
    if args.dpi < 1 or args.dpi > 2400:
        parser.error("--dpi must be between 1 and 2400")
    if not 0 <= args.max_delta <= 255:
        parser.error("--max-delta must be between 0 and 255")
    if args.tol_frac < 0:
        parser.error("--tol-frac must be >= 0")
    if args.jobs < 0:
        parser.error("--jobs must be >= 0")
    return args


def _decode_worker(job):
    """Process-pool worker: fully decode one differing page pair and diff it."""
    ref_path, new_path, max_delta = job
    ref_img = png.load(ref_path)
    new_img = png.load(new_path)
    return diff_images(ref_img, new_img, max_delta)


def _compare_page_index(ref_map, new_map, page_count, max_delta, jobs):
    """Compare every page pair; heavy pages are decoded in parallel processes.

    Pages whose PNG payloads (or filtered scanlines) are identical need no
    decoding at all.  Only pages that really differ are decoded, and only when
    there are enough of them is a process pool used; otherwise the work runs
    inline to keep the common case deterministic and fast.
    """
    results = {}
    pending = []
    meta = {}
    for page in range(1, page_count + 1):
        ref_img = png.load(ref_map[page])
        new_img = png.load(new_map[page])
        ref_geom = (ref_img.width, ref_img.height, ref_img.channels)
        new_geom = (new_img.width, new_img.height, new_img.channels)
        base = {"page": page,
                "ref_size": [ref_img.width, ref_img.height],
                "new_size": [new_img.width, new_img.height],
                "channels": ref_img.channels}
        if ref_geom != new_geom:
            base.update(status="size_mismatch", method=None,
                        differing_pixels=None, total_pixels=None, frac=None,
                        max_delta=None, mean_delta=None, bbox=None)
            results[page] = base
        elif ref_img.idat == new_img.idat:
            base.update(status="ok", method="png-payload",
                        **_zero_metrics(ref_img.width, ref_img.height,
                                        ref_img.channels))
            results[page] = base
        elif ref_img.scanlines() == new_img.scanlines():
            base.update(status="ok", method="scanlines",
                        **_zero_metrics(ref_img.width, ref_img.height,
                                        ref_img.channels))
            results[page] = base
        else:
            meta[page] = base
            pending.append((page, ref_map[page], new_map[page]))

    decoded = {}
    if pending and len(pending) > 2 and jobs > 1:
        jobs_used = min(jobs, len(pending))
        try:
            with ProcessPoolExecutor(max_workers=jobs_used) as pool:
                for (page, _, _), metrics in zip(
                        pending,
                        pool.map(_decode_worker,
                                 [(ref, new, max_delta)
                                  for _, ref, new in pending])):
                    decoded[page] = metrics
        except Exception as exc:  # noqa: BLE001 - fall back to inline decoding
            print(f"pixdiff: warning: parallel decoding unavailable ({exc}); "
                  "falling back to single-process decoding", file=sys.stderr)
            decoded.clear()
    for page, ref_path, new_path in pending:
        metrics = decoded.get(page)
        if metrics is None:
            metrics = _decode_worker((ref_path, new_path, max_delta))
        result = dict(meta[page])
        result.update(status="ok", method="pixels", **metrics)
        results[page] = result
    return [results[page] for page in range(1, page_count + 1)]


def _print_table(pages):
    print(f"{'page':>5}  {'frac':>10}  {'max':>4}  {'bbox':>26}")
    for page in pages:
        number = page["page"]
        if page.get("status") != "ok":
            print(f"{number:>5}  {'SIZE MISMATCH':>10}  {'':>4}  "
                  f"ref {page['ref_size'][0]}x{page['ref_size'][1]} / "
                  f"new {page['new_size'][0]}x{page['new_size'][1]}")
            continue
        bbox = _format_bbox(page.get("bbox"))
        print(f"{number:>5}  {_format_frac(page.get('frac')):>10}  "
              f"{page.get('max_delta'):>4}  {bbox:>26}")


def _print_result(report):
    pages = report["pages"]
    identical = sum(1 for p in pages if p.get("status") == "ok"
                    and p.get("max_delta") == 0)
    print(f"pages: {report['page_count']['ref']}/"
          f"{report['page_count']['new']}  identical pages: {identical}  "
          f"differing pixels: {report['summary']['total_differing_pixels']}  "
          f"max channel delta: {report['summary']['max_delta']}")
    text = report["text"]
    if not text.get("available"):
        print("text: not compared (pdftotext unavailable)")
    elif text.get("equal") is None:
        print("text: not compared (aborted before text extraction)")
    elif text["equal"]:
        print("text: identical")
    else:
        print(f"text: DIFFERS  first page {text['first_diff_page']}  "
              f"pages {text['diff_pages'][:20]}")
        if text.get("context"):
            print(f"  ref: {text['context']['ref']}")
            print(f"  new: {text['context']['new']}")
    verdict = report["verdict"]
    print(f"RESULT: {verdict}")
    for reason in report["reasons"]:
        print(f"  - {reason}")


def main(argv=None):
    args = _parse_args(argv)
    started = time.monotonic()
    generated_at = datetime.datetime.now().astimezone().isoformat(
        timespec="seconds")
    jobs = args.jobs if args.jobs > 0 else (os.cpu_count() or 2)
    try:
        tools = _resolve_tools(args)
    except RuntimeError as exc:
        print(f"pixdiff: ERROR: {exc}", file=sys.stderr)
        return 1
    report = {
        "tool": "pixdiff", "schema": 1, "generated_at": generated_at,
        "argv": sys.argv, "cwd": os.getcwd(),
        "ref": args.ref, "new": args.new, "dpi": args.dpi,
        "thresholds": {"max_delta": args.max_delta,
                       "tol_frac": args.tol_frac},
        "tools": tools, "python": sys.version.split()[0],
        "verdict": "FAIL", "reasons": [], "pages": [],
        "page_count": {"ref": None, "new": None, "match": None},
        "text": {"available": tools.get("pdftotext") is not None,
                 "equal": None, "page_count": {"ref": None, "new": None},
                 "first_diff_page": None, "diff_pages": [], "context": None},
        "pdf_page_sizes": None,
        "summary": {"differing_pages": [], "total_differing_pixels": 0,
                    "max_delta": 0, "max_frac": 0.0},
        "elapsed_s": 0.0, "render_s": 0.0,
    }
    workdir = tempfile.mkdtemp(prefix="pixdiff-")
    try:
        ref_info = read_pdf_info(args.ref, tools["pdfinfo"])
        new_info = read_pdf_info(args.new, tools["pdfinfo"])
        render_started = time.monotonic()
        ref_map = new_map = None
        if ref_info and new_info:
            ref_pages, new_pages = ref_info[0], new_info[0]
            if ref_pages != new_pages:
                _fail_page_count(report, args, ref_pages, new_pages)
            else:
                ref_map, new_map = render_pdfs(
                    args.ref, args.new, ref_pages, new_pages, workdir,
                    args.dpi, tools["pdftoppm"], jobs)
        else:
            ref_map = render_all(args.ref, workdir, "ref", args.dpi,
                                 tools["pdftoppm"])
            new_map = render_all(args.new, workdir, "new", args.dpi,
                                 tools["pdftoppm"])
            ref_pages, new_pages = len(ref_map), len(new_map)
            if ref_pages != new_pages:
                _fail_page_count(report, args, ref_pages, new_pages)
                ref_map = new_map = None
        report["render_s"] = round(time.monotonic() - render_started, 3)
        if ref_map is not None:
            if ref_info and new_info:
                _compare_rendered(report, args, tools, ref_info, new_info,
                                  ref_pages, ref_map, new_map, jobs)
            else:
                _compare_rendered(report, args, tools, None, None,
                                  ref_pages, ref_map, new_map, jobs)
        report["elapsed_s"] = round(time.monotonic() - started, 3)
        if args.report:
            json_path, md_path = write_report(report, args.report)
        else:
            json_path = md_path = None
        print(f"pixdiff: ref={args.ref} new={args.new} dpi={args.dpi} "
              f"(render {report.get('render_s', 0):.2f}s)")
        _print_table(report["pages"])
        _print_result(report)
        if json_path:
            print(f"report: {json_path}")
            print(f"summary: {md_path}")
        return 0 if report["verdict"] == "PASS" else 1
    except (RuntimeError, png.PNGError, OSError) as exc:
        report["elapsed_s"] = round(time.monotonic() - started, 3)
        print(f"pixdiff: ERROR: {exc}", file=sys.stderr)
        if args.report:
            try:
                report["verdict"] = "FAIL"
                report["reasons"] = [f"harness error: {exc}"]
                write_report(report, args.report)
            except OSError:
                pass
        return 1
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


def _fail_page_count(report, args, ref_pages, new_pages):
    report["page_count"] = {"ref": ref_pages, "new": new_pages,
                            "match": False}
    report["verdict"] = "FAIL"
    if ref_pages > new_pages:
        missing = list(range(new_pages + 1, ref_pages + 1))
        report["reasons"].append(
            f"page count mismatch: ref={ref_pages}, new={new_pages}; "
            f"missing pages in new: {missing[:20]}")
        report["missing_pages"] = missing
    else:
        extra = list(range(ref_pages + 1, new_pages + 1))
        report["reasons"].append(
            f"page count mismatch: ref={ref_pages}, new={new_pages}; "
            f"extra pages in new: {extra[:20]}")
        report["extra_pages"] = extra


def _fill_summary(report):
    pages = report["pages"]
    differing = [p["page"] for p in pages
                 if p.get("status") != "ok" or (p.get("frac") or 0) > 0]
    report["summary"] = {
        "differing_pages": differing,
        "total_differing_pixels": sum(
            p.get("differing_pixels") or 0 for p in pages),
        "max_delta": max((p.get("max_delta") or 0 for p in pages), default=0),
        "max_frac": max((p.get("frac") or 0.0 for p in pages), default=0.0),
    }


def _compare_rendered(report, args, tools, ref_info, new_info, page_count,
                      ref_map, new_map, jobs):
    report["page_count"] = {"ref": page_count, "new": page_count,
                            "match": True}
    # PDF-level page sizes (points), when pdfinfo could provide them.
    pdf_sizes = None
    if ref_info and new_info and len(ref_info[1]) == page_count \
            and len(new_info[1]) == page_count:
        mismatched = [ref_page for (ref_page, rw, rh), (new_page, nw, nh)
                      in zip(ref_info[1], new_info[1])
                      if ref_page != new_page
                      or abs(rw - nw) > 1e-3 or abs(rh - nh) > 1e-3]
        pdf_sizes = {"match": not mismatched, "mismatched_pages": mismatched,
                     "ref_page_sizes": ref_info[1],
                     "new_page_sizes": new_info[1]}
        report["pdf_page_sizes"] = pdf_sizes
    ref_text = extract_text_pages(args.ref, tools["pdftotext"])
    new_text = extract_text_pages(args.new, tools["pdftotext"])
    text_result = compare_texts(ref_text, new_text)
    if len(ref_text) != page_count or len(new_text) != page_count:
        text_result["page_count_warning"] = (
            f"pdftotext returned {len(ref_text)}/{len(new_text)} pages for a "
            f"{page_count}-page PDF")
    report["text"] = {"available": True, **text_result}
    pages = _compare_page_index(ref_map, new_map, page_count,
                                args.max_delta, jobs)
    report["pages"] = pages
    reasons = []
    failing_pixels = [p["page"] for p in pages
                      if p.get("status") == "ok"
                      and (p.get("frac") or 0) > args.tol_frac]
    size_mismatch = [p["page"] for p in pages
                     if p.get("status") != "ok"]
    if size_mismatch:
        reasons.append(f"page size mismatch on page(s): {size_mismatch[:20]}")
    if failing_pixels:
        reasons.append(
            f"pixel difference exceeds tol_frac={args.tol_frac:g} on "
            f"page(s): {failing_pixels[:20]}")
    if pdf_sizes and not pdf_sizes["match"]:
        reasons.append("PDF page size differs on page(s): "
                       f"{pdf_sizes['mismatched_pages'][:20]}")
    if not text_result["equal"]:
        detail = (f"text differs (first page {text_result['first_diff_page']}; "
                  f"pages {text_result['diff_pages'][:20]})")
        reasons.append(detail)
    report["verdict"] = "FAIL" if reasons else "PASS"
    report["reasons"] = reasons
    _fill_summary(report)


if __name__ == "__main__":
    sys.exit(main())

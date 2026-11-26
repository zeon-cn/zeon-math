#!/usr/bin/env bash
# ============================================================================
# verify.sh — one-command visual-regression check for the book.
#
#   1. compile main.typ -> build/main.pdf (fails on any compiler diagnostic)
#   2. check the page count against the frozen golden
#   3. check that every embedded font comes from config.toml [fonts] -- a font
#      outside that list means Typst silently fell back (see tools/fontcheck.py)
#   4. rasterise both PDFs and compare page by page, pixel by pixel, plus the
#      extracted text (via tools/pixdiff.py)
#
# Usage:
#   tools/verify.sh                  # compare against the frozen golden
#   tools/verify.sh --ref FILE.pdf   # compare against another golden
#   tools/verify.sh --quick          # 100 dpi instead of 150
#
# The golden is the approved render: build/baseline/zeon-math-1.0.pdf.
# Refresh it only when the visual result is intentionally changed:
#   cp build/main.pdf build/baseline/zeon-math-1.0.pdf
#
# exit 0 = PASS, 1 = FAIL, 2 = environment/golden problem.
# ============================================================================
set -euo pipefail

cd "$(dirname "$0")/.."

PDF="build/main.pdf"
GOLDEN="build/baseline/zeon-math-1.0.pdf"
DPI="${DPI:-150}"
EXPECTED_PAGES="${EXPECTED_PAGES:-}"

# poppler 工具：优先环境变量，其次 PATH，最后回退到本机 Nix 路径。
POPPLER_FALLBACK="/nix/store/q0ld5mmjh89nar306jb0izrcf8phy5v9-poppler-utils-26.10.0/bin"
PDFINFO="${PDFINFO:-}"
if [[ -z "$PDFINFO" ]]; then
  if command -v pdfinfo >/dev/null 2>&1; then PDFINFO="$(command -v pdfinfo)"; else PDFINFO="$POPPLER_FALLBACK/pdfinfo"; fi
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --quick) DPI=100; shift ;;
    --ref) GOLDEN="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [[ ! -f "$GOLDEN" ]]; then
  echo "FAIL: golden PDF not found: $GOLDEN"
  echo "      freeze the approved render first: cp build/main.pdf $GOLDEN"
  exit 2
fi

if [[ -z "$EXPECTED_PAGES" ]]; then
  EXPECTED_PAGES="$("$PDFINFO" "$GOLDEN" | awk '/^Pages:/ {print $2}')"
fi

mkdir -p build
LOG="build/typst.log"

echo "== 1/4  typst compile =="
if ! typst compile main.typ "$PDF" 2> "$LOG"; then
  echo "FAIL: compile error"; cat "$LOG"; exit 1
fi
if [[ -s "$LOG" ]]; then
  echo "FAIL: compiler diagnostics (must be zero):"; cat "$LOG"; exit 1
fi
echo "OK  (no compiler diagnostics)"

echo "== 2/4  page count =="
PAGES="$("$PDFINFO" "$PDF" | awk '/^Pages:/ {print $2}')"
if [[ "$PAGES" != "$EXPECTED_PAGES" ]]; then
  echo "FAIL: expected $EXPECTED_PAGES pages, got $PAGES"; exit 1
fi
echo "OK  ($PAGES pages)"

echo "== 3/4  font whitelist =="
PYTHONDONTWRITEBYTECODE=1 python3 tools/fontcheck.py "$PDF" || exit 1

echo "== 4/4  pixel + text diff @ ${DPI} dpi  (ref: $GOLDEN) =="
PYTHONDONTWRITEBYTECODE=1 python3 tools/pixdiff.py --ref "$GOLDEN" --new "$PDF" --dpi "$DPI" \
  --tol-frac 0 --max-delta 0 \
  --report "build/verify/last"
echo
echo "ALL CHECKS PASSED: the render is identical to the frozen golden."

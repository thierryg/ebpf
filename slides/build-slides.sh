#!/bin/sh
# build-slides.sh -- convert the Markdown slide deck to a 16:9 PDF.
#
# Pipeline:
#   1. diagrams/*.dot  --(Graphviz dot)-->  <build>/diagrams/*.svg
#   2. *.md + theme.css --(pandoc, html5 --section-divs)--> <build>/<name>.html
#   3. overflow check (Chrome only): lists the slides whose content does not
#      fit the 16:9 page (it would be clipped); FAIL_ON_OVERFLOW=1 makes it fatal
#   4. HTML --(headless Chrome/Chromium, or WeasyPrint)--> <name>.pdf
#
# Slide syntax (pandoc Markdown):
#   - YAML title block                 -> title slide
#   - "# Section"                      -> full-page section divider
#   - "## Slide title"                 -> one slide (content must fit one page)
#   - "## Title {.dense}"              -> smaller text for content-heavy slides
#   - "## Title {.code}"               -> smaller code font
#   - "## Title {.image}"              -> image-only slide, picture scaled to fit
#   - "## Title {.shot}"               -> screenshot with a caption below it
#   - "::: credit"                     -> credit line under a third-party figure
#   - "## Title {.tight}"              -> compact tables (combine with .dense/.xdense)
#   - "::: columns" / "::: column"     -> two (or more) columns
#   - "::: notes"                      -> speaker notes, hidden in the PDF
#   - "::: tip" / "::: warn"           -> highlighted call-out boxes
#
# Usage:
#   slides/build-slides.sh [SOURCE.md] [OUTPUT.pdf]
#
# Defaults: SOURCE = slides/ebpf-linux-slides.md,
#           OUTPUT = same name with a .pdf extension, next to the source.
#
# Environment:
#   PDF_ENGINE=chrome|weasyprint   force a PDF engine (default: auto-detect)
#   CHROME=/path/to/chrome         Chrome/Chromium binary to use
#   BUILD_DIR=/path                intermediate files (default: slides/build)
#   FAIL_ON_OVERFLOW=1             stop when a slide overflows (default: warn)
#
# Requirements: pandoc (>= 2.9), graphviz (dot), and google-chrome/chromium
# or weasyprint. Fonts: DejaVu Sans / DejaVu Sans Mono (fonts-dejavu).

set -eu

here=$(cd "$(dirname "$0")" && pwd)
src=${1:-$here/ebpf-linux-slides.md}
src=$(cd "$(dirname "$src")" && pwd)/$(basename "$src")
name=$(basename "$src" .md)
out=${2:-$(dirname "$src")/$name.pdf}
build=${BUILD_DIR:-$here/build}

die() { echo "build-slides.sh: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "'$1' not found ($2)"; }

need pandoc "install pandoc"
need dot "install graphviz"
[ -f "$src" ] || die "source not found: $src"

mkdir -p "$build/diagrams"

# 1. Diagrams
for dotfile in "$here"/diagrams/*.dot; do
  [ -e "$dotfile" ] || continue
  svg="$build/diagrams/$(basename "$dotfile" .dot).svg"
  echo "  DOT   $(basename "$dotfile")"
  dot -Tsvg "$dotfile" -o "$svg"
done

# 2. Markdown -> self-contained HTML (one <section> per slide)
html="$build/$name.html"
echo "  HTML  $(basename "$html")"
if pandoc --help | grep -q -- '--syntax-highlighting'; then
  hl="--syntax-highlighting=pygments"
else
  hl="--highlight-style=pygments"
fi
if pandoc --help | grep -q -- '--embed-resources'; then
  embed="--embed-resources"
else
  embed="--self-contained"
fi
pandoc "$src" \
  --from markdown+pipe_tables+fenced_divs+bracketed_spans-implicit_figures \
  --to html5 \
  --standalone \
  --section-divs \
  "$embed" \
  --resource-path="$build:$here" \
  --css "$here/theme.css" \
  "$hl" \
  -o "$html"

find_chrome() {
  if [ -n "${CHROME:-}" ]; then echo "$CHROME"; return; fi
  for c in google-chrome google-chrome-stable chromium chromium-browser; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return; fi
  done
}

engine=${PDF_ENGINE:-}
chrome=$(find_chrome || true)
if [ -z "$engine" ]; then
  if [ -n "$chrome" ]; then engine=chrome
  elif command -v weasyprint >/dev/null 2>&1; then engine=weasyprint
  else die "no PDF engine: install google-chrome/chromium or weasyprint"
  fi
fi

# 3. Overflow check: render the deck in Chrome, mark every slide whose content
#    is taller or wider than the page, and report their titles.
if [ "$engine" = chrome ] && [ -n "$chrome" ]; then
  echo "  CHECK overflow"
  probe="$build/$name.probe.html"
  sed 's|</body>|<script>window.addEventListener("load",function(){var n=[];document.querySelectorAll("section.level2").forEach(function(s){if(s.scrollHeight>s.clientHeight+2\|\|s.scrollWidth>s.clientWidth+2){var h=s.querySelector("h2");n.push((h?h.textContent:"?").trim()+" ("+(s.scrollHeight-s.clientHeight)+"px)");}});var d=document.createElement("pre");d.id="overflow-report";d.textContent=n.map(function(x){return "OVERFLOW: "+x;}).join("\\n");document.body.appendChild(d);});</script></body>|' "$html" > "$probe"
  profile=$(mktemp -d)
  report=$("$chrome" --headless=new --disable-gpu --no-sandbox \
      --user-data-dir="$profile" --virtual-time-budget=10000 \
      --dump-dom "file://$probe" 2>/dev/null \
    | sed -n '/<pre id="overflow-report">/,/<\/pre>/p' \
    | sed -e 's/<[^>]*>//g' -e 's/&amp;/\&/g' -e 's/&lt;/</g' -e 's/&gt;/>/g' \
    | grep 'OVERFLOW:' || true)
  rm -rf "$profile" "$probe"
  if [ -n "$report" ]; then
    printf '%s\n' "$report" | sed 's/^/  /' >&2
    [ "${FAIL_ON_OVERFLOW:-0}" = 1 ] && die "slides overflow the page"
  fi
fi

# 4. HTML -> PDF
tmp_pdf="$out.tmp.$$"
trap 'rm -f "$tmp_pdf"' EXIT INT TERM
echo "  PDF   $(basename "$out") ($engine)"
case $engine in
  chrome)
    [ -n "$chrome" ] || die "Chrome/Chromium not found (set CHROME=...)"
    profile=$(mktemp -d)
    "$chrome" --headless=new --disable-gpu --no-sandbox \
      --user-data-dir="$profile" \
      --no-pdf-header-footer \
      --print-to-pdf="$tmp_pdf" \
      "file://$html" >/dev/null 2>&1 || { rm -rf "$profile"; die "Chrome failed"; }
    rm -rf "$profile"
    ;;
  weasyprint)
    weasyprint "$html" "$tmp_pdf"
    ;;
  *) die "unknown PDF_ENGINE: $engine" ;;
esac

[ -s "$tmp_pdf" ] || die "empty PDF produced"
head -c 5 "$tmp_pdf" | grep -q '%PDF-' || die "output is not a PDF"
mv -f "$tmp_pdf" "$out"
trap - EXIT INT TERM
echo "  done: $out"

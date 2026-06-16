#!/usr/bin/env bash
# pdf2md - Convert Mexican legal PDFs to Markdown
# Each article becomes a ### subtitle; page headers/footers are cropped.
# Usage:
#   ./pdf2md.sh archivo.pdf              # Single file
#   ./pdf2md.sh *.pdf                    # Batch (all PDFs in directory)
#   ./pdf2md.sh -o ../docs *.pdf         # Batch with output dir
#   ./pdf2md.sh -y 80 -H 650 *.pdf       # Custom crop parameters

set -euo pipefail

# Default crop parameters
CROP_Y=80
CROP_H=650
CROP_W=1000
OUTDIR=""
NO_TITLE=0

print_usage() {
    cat <<EOF
Usage: $0 [options] <file.pdf> [file2.pdf ...]

Convert Mexican legal PDFs to Markdown format.
  - Each article becomes a ### heading
  - Page headers/footers are cropped out via pdftotext
  - Títulos, Capítulos, Libros become ## headings

Options:
  -y <top>      Top crop position in pixels (default: 80)
  -H <height>   Height to extract in pixels (default: 650)
  -W <width>    Width to extract in pixels (default: 1000)
  -o <outdir>   Output directory for .md files (default: same dir as PDF)
  -n            Do NOT auto-detect title as # heading
  -h            Show this help

Examples:
  $0 CPEUM.pdf
  $0 -o ./markdown *.pdf
  $0 -y 100 -H 600 ley.pdf
EOF
    exit 0
}

while getopts "y:H:W:o:nh" opt; do
    case $opt in
        y) CROP_Y="$OPTARG" ;;
        H) CROP_H="$OPTARG" ;;
        W) CROP_W="$OPTARG" ;;
        o) OUTDIR="$OPTARG" ;;
        n) NO_TITLE=1 ;;
        h) print_usage ;;
        *) print_usage ;;
    esac
done
shift $((OPTIND-1))

if [ $# -eq 0 ]; then
    echo "Error: No PDF files specified" >&2
    print_usage
fi

for cmd in pdftotext awk sed; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Error: '$cmd' not found. Install it first." >&2
        exit 1
    fi
done

TOTAL=$#
COUNT=0
ERRORS=0

for pdf in "$@"; do
    COUNT=$((COUNT + 1))

    if [ ! -f "$pdf" ]; then
        echo "[$COUNT/$TOTAL] ERROR: File not found: $pdf" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    base="$(basename "$pdf")"
    name="${base%.pdf}"
    if [ -n "$OUTDIR" ]; then
        mkdir -p "$OUTDIR"
        output="${OUTDIR}/${name}.md"
    else
        dir="$(dirname "$pdf")"
        output="${dir}/${name}.md"
    fi

    echo "[$COUNT/$TOTAL] Converting: $base -> ${output}"

    pdftotext -y "$CROP_Y" -H "$CROP_H" -W "$CROP_W" -nopgbrk -eol unix "$pdf" - 2>/dev/null \
    | awk '
    BEGIN {
        meta_words["adicionado"] = 1
        meta_words["reformado"]  = 1
        meta_words["derogado"]   = 1
        meta_words["declarado"]  = 1
        meta_words["recorrido"]  = 1
        meta_words["Adicionado"] = 1
        meta_words["Reformado"]  = 1
        meta_words["Derogado"]   = 1
        meta_words["Declarado"]  = 1
        meta_words["Recorrido"]  = 1
    }

    # Article headings: Artículo 1o.- / ARTICULO 1o. / ARTÍCULO PRIMERO / etc.
    /^(Artículo|ARTICULO|ARTÍCULO)[[:space:]]/ {
        if (!($2 in meta_words)) {
            print "### " $0
            next
        }
    }

    # Section headings: LIBRO, TITULO, CAPITULO, SECCION
    /^(LIBRO|TÍTULO|TITULO|CAPÍTULO|CAPITULO|SECCIÓN|SECCION)[[:space:]]/ {
        print "## " $0
        next
    }

    # Transitorios section
    /^Transitorios/ {
        print "## Transitorios"
        next
    }

    { print }
    ' > "$output"

    if [ ! -s "$output" ]; then
        echo "  Warning: Empty output. Try adjusting crop with -y and -H." >&2
    fi

    # Auto-detect document title as # heading (unless -n)
    if [ "$NO_TITLE" -eq 0 ]; then
        first=$(head -1 "$output" 2>/dev/null || true)
        # Strip leading whitespace for the check
        first_trimmed="${first#"${first%%[![:space:]]*}"}"
        if [ -n "$first_trimmed" ] && [ "$first" = "${first#\#}" ]; then
            # Match all-caps title lines (legal doc titles)
            if echo "$first_trimmed" | grep -qE '^[A-ZÁÉÍÓÚÑÜ][A-ZÁÉÍÓÚÑÜ][A-ZÁÉÍÓÚÑÜ[:space:],.()/:;\-]*$' && \
               ! echo "$first_trimmed" | grep -qE '^(Artículo|ARTICULO|ARTÍCULO|LIBRO|TÍTULO|TITULO|CAPÍTULO|CAPITULO)'; then
                sed -i "1s/^/# /" "$output"
            fi
        fi
    fi
done

echo "---"
echo "Done. $((TOTAL - ERRORS)) converted, $ERRORS errors."

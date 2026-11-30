#!/bin/sh
# Builds the PDF deliverables: Markdown -> HTML (pandoc) -> PDF (headless Chrome).
set -e
cd "$(dirname "$0")"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
mkdir -p build
for source in src/*.md; do
    name=$(basename "$source" .md)
    pandoc "$source" --standalone --embed-resources --resource-path=src:.. \
        --css src/style.css --metadata pagetitle="$name" -o "build/$name.html"
    "$CHROME" --headless=new --disable-gpu --no-pdf-header-footer \
        --print-to-pdf="$PWD/$name.pdf" "file://$PWD/build/$name.html" 2>/dev/null
    echo "$name.pdf"
done

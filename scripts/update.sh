#!/bin/sh
# Replaces src with a revision of HtmlViewer: a tag, a branch or a commit.
# Usage: scripts/update.sh bd2ffb86d0f127e1da5bb2988180d8900ce836c7
# Then look at the changes with git diff, run tests/run.sh, and change the version in README.md.
# When arti.patch no longer fits, look at each change again.
set -e
if [ $# -ne 1 ]; then
  echo "Usage: $0 <revision of HtmlViewer>" >&2
  exit 2
fi
REVISION=$1
cd "$(dirname "$0")/.."
PATCH=$(pwd)/scripts/arti.patch
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
mkdir -p "$WORK/from" "$WORK/new/src"
curl -fsSL -o "$WORK/htmlviewer.tar.gz" \
  "https://github.com/BerndGabriel/HtmlViewer/archive/$REVISION.tar.gz"
tar -xzf "$WORK/htmlviewer.tar.gz" -C "$WORK/from" --strip-components 1
# What is left out needs Windows or Lazarus: metafiles and the preview with them, GDI+, palettes.
for file in BuffConv.pas FramBrwz.pas framview.pas HSLUtils.pas HtmlBuffer.pas HtmlCaches.pas \
  htmlcons.inc HtmlFonts.pas htmlgif1.pas HTMLGif2.pas HtmlGlobals.pas HtmlImages.pas \
  HtmlPrinter.pas Htmlsbs1.pas HTMLSubs.pas HtmlSymb.pas HTMLUn2.pas htmlview.pas ReadHTML.pas \
  StylePars.pas StyleTypes.pas StyleUn.pas UrlConn.pas URLSubs.pas; do
  tr -d '\r' < "$WORK/from/source/$file" \
    > "$WORK/new/src/$(printf %s "$file" | tr '[:upper:]' '[:lower:]')"
done
(cd "$WORK/new" && GIT_CEILING_DIRECTORIES="$WORK" git apply --whitespace=nowarn "$PATCH")
rm -rf src
mv "$WORK/new/src" src
cp "$WORK/from/package/HTMLVIEW.DCR" design/HtmlView.dcr
cp "$WORK/from/package/FRAMVIEW.DCR" design/FramView.dcr
cp "$WORK/from/package/Frambrwz.dcr" design/FramBrwz.dcr
find src design -type f -exec chmod 644 {} +
echo "src has HtmlViewer $REVISION."

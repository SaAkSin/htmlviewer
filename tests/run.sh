#!/bin/sh
# Compiles all units with the options of Arti Studio, and runs the tests without a screen.
# ARTI_STUDIO is the folder of the sources of Arti Studio, when it is not next to this one.
# LCL_COMPAT is the folder of the package lcl-compat, in the same way.
# Set FPC to the compiler to choose another one.
set -e
cd "$(dirname "$0")/.."
ARTI_STUDIO=${ARTI_STUDIO:-$(cd .. && pwd)/arti-studio}
if [ ! -f "$ARTI_STUDIO/src/vcl/Vcl.Controls.pas" ]; then
  echo "There is no Arti Studio in $ARTI_STUDIO. Set ARTI_STUDIO." >&2
  exit 1
fi
LCL_COMPAT=${LCL_COMPAT:-$(cd .. && pwd)/lcl-compat}
if [ ! -f "$LCL_COMPAT/src/lclintf.pas" ]; then
  echo "There is no lcl-compat in $LCL_COMPAT. Set LCL_COMPAT." >&2
  exit 1
fi
PACKAGE_PATHS="-dVCL_HEADLESS -Fusrc -Fisrc -Fudesign -Fu$LCL_COMPAT/src
  -Fu$ARTI_STUDIO/src/vcl
  -Fu$ARTI_STUDIO/src/lnet/src -Fi$ARTI_STUDIO/src/lnet/src"
. scripts/fpc.sh
OUT=build/tests
rm -rf "$OUT"
mkdir -p "$OUT/design"
# The package for the palette has to name every unit.
sed -n "s|.* in '\.\./\(.*\)'.*|\1|p" packages/HtmlViewer.dpk | sort > "$OUT/listed"
find src design -name '*.pas' -o -name '*.pp' | sort > "$OUT/found"
diff "$OUT/listed" "$OUT/found"
compile -v0e -gl "-FU$OUT" "-FE$OUT" tests/HtmlTests.dpr
"$OUT/HtmlTests"
PACKAGE_PATHS="$PACKAGE_PATHS -Fu$ARTI_STUDIO/src/ide -Fu$ARTI_STUDIO/src/packages
  -Fu$ARTI_STUDIO/src/terminal -Fu$ARTI_STUDIO/src/sql -Fu$ARTI_STUDIO/src/uml
  -Fu$ARTI_STUDIO/src/paravel/src -Fu$ARTI_STUDIO/src/mcp/src -Fu$ARTI_STUDIO/src/update
  -Fu$ARTI_STUDIO/src/misihi/tools"
compile -v0e -gl "-FU$OUT/design" "-FE$OUT" tests/DesignTests.dpr
"$OUT/DesignTests" "$(pwd)/packages/HtmlViewer.dpk"

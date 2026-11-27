#!/bin/sh
# Assembles a folder you can put on any static host: the page and the browser build, no game files (each
# player picks their own game folder, which stays in their browser).
#   web/make_site.sh [out]     (default: site/; run build_web.sh first)
# The host must send COOP/COEP headers on every file or threads are disabled; the _headers file written here
# does that on Cloudflare Pages and Netlify. Elsewhere, set these yourself:
#   Cross-Origin-Opener-Policy: same-origin
#   Cross-Origin-Embedder-Policy: require-corp
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-site}
[ -f "$R/build_web/www/recomp.wasm" ] || { echo "run ./build_web.sh first" >&2; exit 1; }
mkdir -p "$OUT/build"
for f in index.html loader.js netplay.js audio-worklet.js inter-latin.woff2 inter-latin-ext.woff2 inter-LICENSE.txt; do
    cp "$R/web/$f" "$OUT/$f"
done
# NETPLAY=<room server URL>: the page uses that room server without ?netplay= in the link
if [ -n "$NETPLAY" ]; then
    perl -0pi -e 's|<meta charset="utf-8">|<meta charset="utf-8">\n<meta name="rc-netplay" content="'"$NETPLAY"'">|' "$OUT/index.html"
    grep -q 'name="rc-netplay"' "$OUT/index.html" || { echo "make_site: could not add the netplay meta tag" >&2; exit 1; }
fi
cp "$R/build_web/www/recomp.js" "$OUT/build/"
# the module goes up in 20 MB pieces (Cloudflare Pages caps files at 25 MiB); loader.js joins them
rm -f "$OUT"/build/recomp.wasm "$OUT"/build/recomp.wasm.*
split -b 20000000 -a 1 "$R/build_web/www/recomp.wasm" "$OUT/build/recomp.wasm."
SUM=$(shasum -a 256 "$R/build_web/www/recomp.wasm" | cut -c1-64)
PARTS=$(cd "$OUT/build" && ls recomp.wasm.? | sed 's/.*/"&"/' | paste -sd, -)
echo "{\"sha256\":\"$SUM\",\"parts\":[$PARTS]}" > "$OUT/build/recomp.wasm.parts"
cat > "$OUT/_headers" <<'H'
/*
  Cross-Origin-Opener-Policy: same-origin
  Cross-Origin-Embedder-Policy: require-corp
  Cross-Origin-Resource-Policy: same-origin
  X-Robots-Tag: noindex
H
echo "$OUT/: page + build ($(du -sh "$OUT" | cut -f1)); upload it to a static host with the headers above"

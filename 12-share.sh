#!/usr/bin/env bash
# Build a shareable summary of 10-standalone.sh results with no target-identifying data:
# no scheme/host/IPs/emails, no absolute paths. Vendor entries keep only public package info.
#   T=https://target ./12-share.sh                   writes $OUT/share.txt
#   REDACT_MODULES=1 T=... ./12-share.sh            also replace module folder names with module-N
# Review share.txt before sharing it anywhere: in-house module names can still identify a client.
set -u
OUT=${OUT:-audit}
: "${T:?set T to the target base URL so it can be stripped}"
for f in standalone-vendor.txt leftovers.txt; do
  [[ -f $OUT/$f ]] || { echo "$OUT/$f not found; run 10-standalone.sh first"; exit 1; }
done
HOST=$(sed -E 's#^[a-z]+://##; s#[:/].*##' <<< "$T")
S="$OUT/share.txt"

# version of a package as installed in a given module (from packages.txt, if present)
ver() { [[ -f $OUT/packages.txt ]] && awk -v m="$1" -v p="$2" '$1==m && $2==p {print $3; exit}' "$OUT/packages.txt"; }

{
  echo "# standalone candidates (anonymised)"
  echo "# generated $(date -u +%Y-%m-%d)"
  echo
  echo "## vendor scripts: package | installed version | path inside package | copies"
  sed -E 's#^.*/modules/([^/]+)/(.*/)?vendor/([^/]+/[^/]+)/(.*)$#\1 \3 \4#' "$OUT/standalone-vendor.txt" |
  while read -r mod pkg path; do
    echo "$pkg | $(ver "$mod" "$pkg") | $path"
  done | sort | uniq -c | awk '{c=$1; $1=""; sub(/^ /,""); print $0 " | " c}'
  echo
  echo "## leftover-style files under modules: module folder / path"
  sed -E 's#^.*/modules/##' "$OUT/leftovers.txt" | sort -u
} > "$S.tmp"

if [[ ${REDACT_MODULES:-} == 1 ]]; then
  sed -E 's#^.*/modules/([^/]+)/.*#\1#' "$OUT/leftovers.txt" | sed -E 's/_v[0-9].*$//' | sort -u |
    awk '{print $0 "\tmodule-" NR}' > "$OUT/share-module-map.txt"
  while IFS=$'\t' read -r name alias; do
    sed -i -E "s#^${name}(_v[0-9][^/]*)?/#${alias}\1/#" "$S.tmp"
  done < "$OUT/share-module-map.txt"
  echo "module name map kept locally (do not share): $OUT/share-module-map.txt"
fi

# scrub anything host-like as a safety net
sed -E -i \
  -e "s#[a-zA-Z]+://[^ |]+#<url>#g" \
  -e "s#${HOST//./\\.}#<host>#gI" \
  -e 's#\b([0-9]{1,3}\.){3}[0-9]{1,3}\b#<ip>#g' \
  -e 's#[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}#<email>#g' \
  -e 's#/(var|home|srv|opt)/[^ |]*#<path>#g' "$S.tmp"
mv "$S.tmp" "$S"

if grep -qiF "$HOST" "$S"; then echo "WARNING: host still present in $S, do not share"; exit 1; fi
echo "wrote $S ($(wc -l < "$S") lines). Read it before sharing; check module names in the leftovers section."

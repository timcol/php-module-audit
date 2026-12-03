#!/usr/bin/env bash
# Find PHP files that may run on their own (without REDCap loaded): vendor example/demo/test/tool
# scripts, and common leftover filenames. Lists only, from files.txt: nothing is requested.
# Review each candidate in the package's public source at the installed version BEFORE requesting it.
# Output: $OUT/standalone-vendor.txt, standalone-packages.txt, leftovers.txt
set -u
OUT=${OUT:-audit}
[[ -f $OUT/files.txt ]] || { echo "$OUT/files.txt not found; run 01-crawl.sh first"; exit 1; }

# 1. vendor scripts in example/demo/test/tool-style folders
grep -E '/vendor/[^/]+/[^/]+/(.*/)?(examples?|demos?|samples?|tests?|tools|bin|scripts?|utils?|docs?)/[^/]*\.(php|phtml|php[0-9]?)$' \
  "$OUT/files.txt" > "$OUT/standalone-vendor.txt"
echo "vendor script candidates: $(wc -l < "$OUT/standalone-vendor.txt")"

# package -> count, with installed version(s) from packages.txt if available
echo "--- by package (count  package  installed versions)"
sed -E 's#.*/vendor/([^/]+/[^/]+)/.*#\1#' "$OUT/standalone-vendor.txt" | sort | uniq -c | sort -rn |
while read -r n pkg; do
  v=""
  [[ -f $OUT/packages.txt ]] && v=$(awk -v p="$pkg" '$2==p{print $3}' "$OUT/packages.txt" | sort -uV | paste -sd, -)
  printf '%5s  %-45s %s\n' "$n" "$pkg" "${v:--}"
done | tee "$OUT/standalone-packages.txt" | head -40

# 2. common leftover filenames anywhere under the modules
grep -iE '/(phpinfo|info|i|test|tests?_?[a-z]*|debug|adminer|shell|cmd|upload|uploader|install|installer|setup|config|backup|dump|db|sql|old|temp|tmp)\.(php|phtml)$' \
  "$OUT/files.txt" | sort > "$OUT/leftovers.txt"
echo
echo "--- leftover-style filenames: $(wc -l < "$OUT/leftovers.txt")"
sed -E 's#.*/([^/]+)$#\1#' "$OUT/leftovers.txt" | sort | uniq -c | sort -rn | head -20
echo
echo "full lists: $OUT/standalone-vendor.txt  $OUT/leftovers.txt"

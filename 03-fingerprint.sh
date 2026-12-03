#!/usr/bin/env bash
# Download metadata files and extract names/versions.
# Output: $OUT/meta.txt, $OUT/meta/, $OUT/versions.txt
set -u
source "$(dirname "$0")/common.sh"

grep -iE '/(composer\.json|config\.json|package\.json|readme[^/]*|changelog[^/]*|[^/]*\.xml|info\.yml|version[^/]*)$' \
  "$OUT/files.txt" > "$OUT/meta.txt"

while read -r u; do
  f="$OUT/meta/${u#*://}"
  mkdir -p "$(dirname "$f")"
  curl -s -m 10 "${EXTRA[@]}" -o "$f" "$u"
done < "$OUT/meta.txt"

grep -rioE '"(name|version)" *: *"[^"]+"|<(name|version)>[^<]+|^(stable tag|version): *.*' "$OUT/meta/" \
  | sort -u | tee "$OUT/versions.txt"

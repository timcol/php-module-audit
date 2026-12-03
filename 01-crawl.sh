#!/usr/bin/env bash
# Crawl Apache directory listings. Only directories are requested; files are never fetched.
# Output: $OUT/modules.txt dirs.txt files.txt nolist.txt php.txt
set -u
source "$(dirname "$0")/common.sh"

: > "$OUT/dirs.txt"; : > "$OUT/nolist.txt"

crawl() {
  local page h
  page=$(curl -s -m 10 "${EXTRA[@]}" "$1")
  [[ $page == *"<title>Index of"* ]] || { echo "$1" >> "$OUT/nolist.txt"; return; }
  echo "$1" >> "$OUT/dirs.txt"
  grep -oE 'href="[^"?/#][^"]*"' <<< "$page" | cut -d'"' -f2 | grep -v '://' |
  while read -r h; do
    if [[ $h == */ ]]; then crawl "$1$h"; else echo "$1$h"; fi
  done
}

curl -s -m 10 "${EXTRA[@]}" "$T$BASE" | grep -oE 'href="[^"?/#][^"]*/"' | cut -d'"' -f2 > "$OUT/modules.txt"
crawl "$T$BASE" > "$OUT/files.txt"
grep '\.php$' "$OUT/files.txt" > "$OUT/php.txt"

wc -l "$OUT"/{modules,dirs,files,nolist,php}.txt
echo "--- extensions"
grep -oE '\.[A-Za-z0-9]+$' "$OUT/files.txt" | sort | uniq -c | sort -rn

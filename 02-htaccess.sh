#!/usr/bin/env bash
# Check each module for its own .htaccess (403 = present, 404 = absent).
# Output: $OUT/htaccess.txt
set -u
source "$(dirname "$0")/common.sh"

sed "s#^#$T$BASE#; s#\$#.htaccess#" "$OUT/modules.txt" | check | sort > "$OUT/htaccess.txt"

echo "403 (has .htaccess): $(grep -c '^403' "$OUT/htaccess.txt")"
echo "--- 404 (no .htaccess)"
grep '^404' "$OUT/htaccess.txt"

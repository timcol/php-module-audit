#!/usr/bin/env bash
# Probe backup/swap variants of every .php file, plus hidden files in every listed directory.
# Output: $OUT/variants.txt, $OUT/results.txt, $OUT/hits.txt
set -u
source "$(dirname "$0")/common.sh"

echo "--- baseline (missing file)"
echo "$T${BASE}zzqx_nope_$RANDOM.php~" | check

sed -E 's#(.*/)([^/]+)$#\1\2~\n\1.\2.swp\n\1\2.bak\n\1\2.old\n\1\2.orig\n\1\2.save\n\1\2.txt\n\1%23\2%23#' \
  "$OUT/php.txt" > "$OUT/variants.txt"

while read -r d; do
  for f in .git/HEAD .env .svn/entries .DS_Store .user.ini; do echo "$d$f"; done
done < "$OUT/dirs.txt" >> "$OUT/variants.txt"

echo "requests: $(wc -l < "$OUT/variants.txt")"
[[ ${YES:-} == 1 ]] || { read -r -p "continue? [y/N] " a; [[ $a == y ]] || exit 0; }

check < "$OUT/variants.txt" > "$OUT/results.txt"
grep -v '^404' "$OUT/results.txt" | sort | tee "$OUT/hits.txt"

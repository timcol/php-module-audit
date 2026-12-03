#!/usr/bin/env bash
# Build "module newest-version" for every distinct module in modules.txt, let you review it,
# then optionally upload it encrypted (AES-256-CBC, PBKDF2 200000) to termbin.
#   ./13-module-list.sh                      build + review only
#   P='passphrase' UPLOAD=1 ./13-module-list.sh   build, review, encrypt, upload
# Output: $OUT/module-list.txt
set -u
OUT=${OUT:-audit}
[[ -f $OUT/modules.txt ]] || { echo "$OUT/modules.txt not found; run 01-crawl.sh first"; exit 1; }

sed -E 's#/$##' "$OUT/modules.txt" | sed -E 's#_v([0-9][^ ]*)$# \1#' |
  awk 'NF==1{print $1, "-"; next} {print}' | sort -k1,1 -k2,2V |
  awk '{last[$1]=$2} END{for (m in last) print m, last[m]}' | sort > "$OUT/module-list.txt"

echo "distinct modules: $(wc -l < "$OUT/module-list.txt")  ->  $OUT/module-list.txt"
echo "Review it now (q to quit). Delete any line you don't want to share before uploading."
${PAGER:-less} "$OUT/module-list.txt"

[[ ${UPLOAD:-} == 1 ]] || { echo "not uploading (set UPLOAD=1 and P=... to upload)"; exit 0; }
: "${P:?set P to the passphrase}"
read -r -p "upload encrypted copy to termbin? [y/N] " a; [[ $a == y ]] || exit 0
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -a -in "$OUT/module-list.txt" -pass pass:"$P" | nc termbin.com 9999
echo "(encrypted with -iter 200000; send the link and the passphrase)"

#!/usr/bin/env bash
# Shortlist modules that bundle libraries with critical/high advisories, and identify them
# (REDCap EM config.json name/namespace) so their source can be found online.
#   ./07-targets.sh                 critical + high
#   MIN=critical ./07-targets.sh    critical only
#   SKIP="CVE-2026-24765 CVE-2017-9841" ./07-targets.sh   ignore advisories not reachable here
# Output: $OUT/targets.txt (module package cve severity), $OUT/target-modules.txt
set -u
source "$(dirname "$0")/common.sh"
F="$OUT/composer-audit.txt"
[[ -f $F ]] || { echo "$F not found; run 05-dependencies.sh first"; exit 1; }
MIN=${MIN:-high}
SKIP=${SKIP:-CVE-2026-24765}

awk -v min="$MIN" -v skip=" $SKIP " '
  /^=== /{m=$2; sub(/__.*/, "", m)}
  /^Package:/{p=$2; s="unrated"; c="-"}
  /^Severity:/{s=$2}
  /^CVE:/{c=$2}
  /^Advisory ID:/{if (c=="-") c=$3}
  /^Title:/{
    ok = (s=="critical") || (min=="high" && s=="high")
    if (ok && index(skip, " " c " ")==0) print m, p, c, s
  }' "$F" | sort -u > "$OUT/targets.txt"

cut -d' ' -f1 "$OUT/targets.txt" | sort -uV > "$OUT/target-modules.txt"
echo "modules with $MIN+ advisories (skipping: $SKIP): $(wc -l < "$OUT/target-modules.txt")"
echo

# Group by module prefix (folder name without _vX.Y.Z)
echo "=== by module"
while read -r m; do
  prefix=${m%_v[0-9]*}
  pk=$(awk -v m="$m" '$1==m{print $2}' "$OUT/targets.txt" | sort -u | paste -sd, -)
  echo "$prefix $m $pk"
done < "$OUT/target-modules.txt" | sort -V |
  awk '{if ($1!=last) {print ""; print "## " $1; last=$1} print "   " $2 "  [" $3 "]"}'
echo

# Identify each prefix from the newest version's config.json
echo "=== identification (config.json of newest version per module)"
for prefix in $(sed -E 's/_v[0-9].*//' "$OUT/target-modules.txt" | sort -u); do
  newest=$(grep -E "^${prefix}_v[0-9]" "$OUT/target-modules.txt" | sort -V | tail -1)
  newest=${newest:-$prefix}
  url="$T$BASE$newest/config.json"
  info=$(curl -s -m 10 "${EXTRA[@]}" "$url" | jq -r '[.name // "?", .namespace // "?"] | join(" | ")' 2>/dev/null)
  ns=$(cut -d'|' -f2 <<< "$info" | sed 's/^ *//; s/\\\\/\\/g')
  echo "$prefix  ->  ${info:-no config.json}"
  [[ -n $ns && $ns != "?" ]] && echo "    https://github.com/search?type=code&q=$(jq -rn --arg q "\"namespace $ns\"" '$q|@uri')"
done

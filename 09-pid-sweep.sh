#!/usr/bin/env bash
# Slowly sweep project IDs against one NOAUTH module page to find projects where the module is enabled.
# Only pid changes; stop and review once enabled projects appear.
#   T=https://target ./09-pid-sweep.sh                       defaults: Advanced Graphs public dashboard
#   PREFIX=x PAGE=y.php QUERY='&foo=1' FROM=1 TO=100 DELAY=1 ./09-pid-sweep.sh
# Output: $OUT/pid-sweep-<prefix>.txt
set -u
source "$(dirname "$0")/common.sh"
REDCAP=${REDCAP:-$T}
PREFIX=${PREFIX:-advanced_graphs_for_reports}
PAGE=${PAGE:-view_dash_public.php}
QUERY=${QUERY:-&dash_id=1}
FROM=${FROM:-1}; TO=${TO:-100}; DELAY=${DELAY:-1}

U="$REDCAP/api/?type=module&prefix=$PREFIX&page=$PAGE&NOAUTH$QUERY"
echo "base: $U&pid=N   (pid $FROM..$TO, ${DELAY}s apart)"

for pid in $(seq "$FROM" "$TO"); do
  msg=$(curl -s -m 15 "${EXTRA[@]}" "$U&pid=$pid" |
        grep -oiE 'not currently enabled|disabled systemwide|invalid dashboard[^<]*|not a publicly available[^<]*|does not exist[^<]*|login' | head -1)
  echo "$pid ${msg:-(other - open in browser)}"
  sleep "$DELAY"
done | tee "$OUT/pid-sweep-$PREFIX.txt"

echo "--- projects where the module responded beyond 'not enabled':"
grep -viE 'not currently enabled' "$OUT/pid-sweep-$PREFIX.txt" || echo "(none)"

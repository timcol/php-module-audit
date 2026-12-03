#!/usr/bin/env bash
# Slowly sweep project IDs against one NOAUTH module page to find projects where the module is enabled.
# Only pid changes; stop and review once enabled projects appear.
#   T=https://target ./09-pid-sweep.sh                       defaults: Advanced Graphs public dashboard
#   PREFIX=x PAGE=y.php QUERY='&foo=1' FROM=1 TO=100 DELAY=1 ./09-pid-sweep.sh
#   FROM=300 TO=100000 STOP_AFTER=100 ./09-pid-sweep.sh      run until 100 missing projects in a row
# A 302 redirect to / means REDCap has no such project.
# Output: $OUT/pid-sweep-<prefix>.txt (appended, so runs over several ranges add up)
set -u
source "$(dirname "$0")/common.sh"
REDCAP=${REDCAP:-$T}
PREFIX=${PREFIX:-advanced_graphs_for_reports}
PAGE=${PAGE:-view_dash_public.php}
QUERY=${QUERY:-&dash_id=1}
FROM=${FROM:-1}; TO=${TO:-100}; DELAY=${DELAY:-1}
STOP_AFTER=${STOP_AFTER:-0}   # stop after this many "no project" results in a row (0 = never)

U="$REDCAP/api/?type=module&prefix=$PREFIX&page=$PAGE&NOAUTH$QUERY"
echo "base: $U&pid=N   (pid $FROM..$TO, ${DELAY}s apart)"

miss=0
for pid in $(seq "$FROM" "$TO"); do
  body=$(curl -s -m 15 "${EXTRA[@]}" -w '\n%{http_code} %{redirect_url}' "$U&pid=$pid")
  read -r code loc <<< "$(tail -1 <<< "$body")"
  if [[ $code == 30* ]]; then
    msg="no project (redirect $code to ${loc:-?})"; miss=$((miss+1))
  else
    miss=0
    msg=$(grep -oiE 'not currently enabled|disabled systemwide|invalid dashboard[^<]*|not a publicly available[^<]*|does not exist[^<]*|login' <<< "$body" | head -1)
    msg="${msg:-(other $code - open in browser)}"
  fi
  echo "$pid $msg"
  if (( STOP_AFTER > 0 && miss >= STOP_AFTER )); then echo "stopping: $miss missing projects in a row"; break; fi
  sleep "$DELAY"
done | tee -a "$OUT/pid-sweep-$PREFIX.txt"

echo "--- projects where the module responded beyond 'not enabled':"
grep -viE 'not currently enabled|no project|^stopping' "$OUT/pid-sweep-$PREFIX.txt" || echo "(none)"
echo "real projects: $(grep -c 'not currently enabled' "$OUT/pid-sweep-$PREFIX.txt")  missing ids: $(grep -c 'no project' "$OUT/pid-sweep-$PREFIX.txt")"
echo "highest real project id: $(grep -vE 'no project|^stopping' "$OUT/pid-sweep-$PREFIX.txt" | tail -1 | cut -d' ' -f1)"

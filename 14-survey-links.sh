#!/usr/bin/env bash
# Find public REDCap survey links for the target from the Wayback Machine (passive), then optionally
# open each survey page once (GET only, never submits) and list which External Modules it loads.
#   T=https://target ./14-survey-links.sh               passive: archive lookup only
#   CHECK=1 T=https://target ./14-survey-links.sh       also GET each live survey page (1 per DELAY s)
#   LOOK_FOR=Dupcheck CHECK=1 ...                       highlight pages containing this string
#   SURVEY_PATH=/redcap/surveys/ ...                     if surveys live under a sub-path (default /surveys/)
# Output: $OUT/survey-links.txt, $OUT/survey-modules.txt, $OUT/survey-pages/
set -u
source "$(dirname "$0")/common.sh"
HOST=$(sed -E 's#^[a-z]+://##; s#[:/].*##' <<< "$T")
DELAY=${DELAY:-2}
LOOK_FOR=${LOOK_FOR:-Dupcheck}

echo "--- Wayback Machine: archived URLs with a survey hash for $HOST"
: > "$OUT/survey-archive-raw.txt"
for q in "${HOST}/surveys/*" "${HOST}/*/surveys/*"; do
  curl -s -m 180 "http://web.archive.org/cdx/search/cdx?url=$q&output=txt&fl=original&collapse=urlkey" >> "$OUT/survey-archive-raw.txt"
done
grep -oE '[?&]s=[A-Za-z0-9]{6,}' "$OUT/survey-archive-raw.txt" | cut -d= -f2 | sort -u > "$OUT/survey-hashes.txt"
echo "archived URLs: $(wc -l < "$OUT/survey-archive-raw.txt")  distinct survey hashes: $(wc -l < "$OUT/survey-hashes.txt")"
SURVEY_PATH=${SURVEY_PATH:-/surveys/}
sed "s#^#$T$SURVEY_PATH?s=#" "$OUT/survey-hashes.txt" > "$OUT/survey-links.txt"
echo "links: $OUT/survey-links.txt"
echo "Also try by hand: search engines for  site:$HOST inurl:surveys  and  \"$HOST/surveys/?s=\""

[[ ${CHECK:-} == 1 ]] || { echo "(set CHECK=1 to open each survey page once and list the modules it loads)"; exit 0; }

echo
echo "--- opening each survey page once (GET only; ${DELAY}s apart)"
mkdir -p "$OUT/survey-pages"
: > "$OUT/survey-modules.txt"
while read -r h; do
  f="$OUT/survey-pages/$h.html"
  code=$(curl -s -m 20 "${EXTRA[@]}" -L -o "$f" -w '%{http_code}' "$T$SURVEY_PATH?s=$h")
  title=$(grep -oiE '<title>[^<]*' "$f" | head -1 | sed 's/<title>//I' | cut -c1-60)
  state=live
  grep -qiE 'survey (is|has been) (closed|offline|inactive)|no longer (active|available)|not active|survey has expired' "$f" && state=closed
  mods=$( { grep -oE '/modules/[A-Za-z0-9_-]+_v[0-9][^/"'"'"' ]*' "$f" | sed -E 's#/modules/##; s#_v[0-9].*##'
            grep -oE '[?&;]prefix=[A-Za-z0-9_-]+' "$f" | cut -d= -f2; } | sort -u | paste -sd, -)
  hit=""; grep -q "$LOOK_FOR" "$f" && hit="  <== contains '$LOOK_FOR'"
  echo "$h  http=$code  $state  [$title]  ${mods:-no module JS}$hit" | tee -a "$OUT/survey-modules.txt"
  sleep "$DELAY"
done < "$OUT/survey-hashes.txt"

echo
echo "--- surveys containing '$LOOK_FOR':"
grep -F "<== contains" "$OUT/survey-modules.txt" || echo "(none)"

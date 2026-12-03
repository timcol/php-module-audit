#!/usr/bin/env bash
# 1. Pull every module's config.json (REDCap External Modules) and list the pre-auth / no-CSRF surface.
# 2. Download readable non-PHP text files (outside vendor/node_modules) and grep them for secrets and endpoints.
#   REDCAP=https://redcap.example ./08-surface.sh   (REDCap web root for NOAUTH URLs; defaults to $T)
#   ALLFILES=1 ./08-surface.sh                     include vendor/ and node_modules/ in the secrets scan
# Output: $OUT/configs/, surface.txt, noauth-urls.txt, text/, secrets.txt, endpoints.txt
set -u
source "$(dirname "$0")/common.sh"
command -v jq >/dev/null || { echo "jq is required"; exit 1; }
REDCAP=${REDCAP:-$T}

# ---------- 1. config.json surface ----------
mkdir -p "$OUT/configs"
# every module folder, listed or not (folders with an index.php hide their listing but still serve config.json)
sed -E 's#/$##' "$OUT/modules.txt" | sed "s#^#$T$BASE#; s#\$#/config.json#" > "$OUT/configs.txt"
echo "config.json files: $(wc -l < "$OUT/configs.txt")"
while read -r u; do
  m=${u#"$T$BASE"}; m=${m%/config.json}
  [[ -s $OUT/configs/$m.json ]] && jq -e . "$OUT/configs/$m.json" >/dev/null 2>&1 && continue   # already have it
  curl -s -m 10 "${EXTRA[@]}" -o "$OUT/configs/$m.json" "$u"
  jq -e . "$OUT/configs/$m.json" >/dev/null 2>&1 || { echo "no usable config.json: $m" >&2; rm -f "$OUT/configs/$m.json"; }
done < "$OUT/configs.txt"

# module  kind  item
for f in "$OUT"/configs/*.json; do
  m=$(basename "$f" .json)
  jq -r --arg m "$m" '
    def items(k): (.[k] // []) | if type=="array" then .[] else . end
                  | if type=="object" then (.name // .action // .page // tostring) else tostring end;
    ( ["no-auth-pages","no-csrf-pages","no-auth-ajax-actions","auth-ajax-actions","api-actions"][] as $k
      | (items($k) | "\($m) \($k) \(.)") ),
    ( (.links // {}) | to_entries[] | .key as $area | .value[]? | "\($m) link-\($area) \(.url // "?")" ),
    ( (.crons // [])[]? | "\($m) cron \(.cron_name // .method // "?")" ),
    ( if .["enable-every-page-hooks-on-system-pages"] == true then "\($m) flag every-page-hooks-on-system-pages" else empty end ),
    ( if .["enable-no-auth-logging"] == true then "\($m) flag no-auth-logging" else empty end )
  ' "$f" 2>/dev/null || echo "$m parse-error -" >&2
done | sort -V > "$OUT/surface.txt"

echo "--- counts by kind"
cut -d' ' -f2 "$OUT/surface.txt" | sort | uniq -c | sort -rn

echo "--- no-auth pages and actions (newest version of each module first)"
grep -E ' (no-auth-pages|no-auth-ajax-actions|api-actions) ' "$OUT/surface.txt" | sort -V -r | awk '{print "  " $0}'

# Wrapper URLs for no-auth pages (prefix = folder name without _vX.Y.Z).
# Page names are used exactly as declared: REDCap only matches the literal config entry (with or without .php).
grep ' no-auth-pages ' "$OUT/surface.txt" | while read -r m _ p; do
  prefix=${m%_v[0-9]*}
  echo "$REDCAP/api/?type=module&prefix=$prefix&page=$p&NOAUTH   # $m"
done | sort -u > "$OUT/noauth-urls.txt"
echo "NOAUTH wrapper URLs: $OUT/noauth-urls.txt ($(wc -l < "$OUT/noauth-urls.txt"))"

# ---------- 2. readable files: secrets and endpoints ----------
EXT='inc|sql|log|txt|json|ya?ml|ini|conf|cfg|env|xml|js|md|csv|bak|old|orig|save|dist|example|sample|twig|tpl|html?'
filter() { if [[ ${ALLFILES:-} == 1 ]]; then cat; else grep -vE '/(vendor|node_modules)/'; fi; }
grep -iE "\.($EXT)$|/\.env[^/]*$" "$OUT/files.txt" | filter > "$OUT/text.txt"
echo
echo "readable text files to fetch: $(wc -l < "$OUT/text.txt")"

mkdir -p "$OUT/text"
export OUT CURL_OPTS="${CURL_OPTS:-}"
xargs -P "$THREADS" -I{} bash -c 'read -r -a E <<< "$CURL_OPTS"; f="$OUT/text/${1#*://}"
  [[ -s $f ]] || { mkdir -p "$(dirname "$f")"; curl -s -m 15 "${E[@]}" -o "$f" "$1"; }' _ {} < "$OUT/text.txt"

grep -rnIiE \
  "(pass(word|wd)?|secret|api[_-]?key|apikey|token|auth[_-]?key|client[_-]?secret|private[_-]?key)['\"]?[[:space:]]*[:=>]+[[:space:]]*['\"][^'\"]{4,}|-----BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|(mysql|pgsql|mongodb|redis|smtp)://[^[:space:]'\"]+|hooks\.slack\.com/services/|xox[baprs]-[0-9A-Za-z-]{10,}|sk_live_[0-9a-zA-Z]{10,}|gh[pousr]_[0-9A-Za-z]{30,}" \
  "$OUT/text" 2>/dev/null | cut -c1-300 | sort -u > "$OUT/secrets.txt"
echo "--- possible secrets: $(wc -l < "$OUT/secrets.txt") (see $OUT/secrets.txt)"
head -40 "$OUT/secrets.txt"

grep -rhoIE "(ajax|fetch|\\\$\.(get|post)|url)[^;]{0,40}['\"][^'\"]*(\.php|page=|prefix=|action=|/api/)[^'\"]*['\"]|getUrl\(['\"][^'\"]+['\"]|ajax\(['\"][^'\"]+['\"]" \
  "$OUT/text" --include=*.js --include=*.twig --include=*.tpl --include=*.html 2>/dev/null | sort | uniq -c | sort -rn > "$OUT/endpoints.txt"
echo "--- endpoints referenced in JS/templates: $(wc -l < "$OUT/endpoints.txt") (see $OUT/endpoints.txt)"

#!/usr/bin/env bash
# List which External Modules each saved survey page loads (from 14-survey-links.sh CHECK=1),
# by module folder paths (/modules/<name>_vX/...) and prefix=<name> in the page. No requests are sent.
#   ./15-survey-modules.sh
#   INTERESTING='name1|name2' ./15-survey-modules.sh    override the highlight list
# Also searches each page for module-specific inline code (signatures), since many modules add
# inline JS without loading files from /modules/.
# Output: $OUT/survey-modules2.txt, $OUT/survey-signatures.txt
set -u
OUT=${OUT:-audit}
D="$OUT/survey-pages"
ls "$D"/*.html >/dev/null 2>&1 || { echo "no saved pages in $D; run CHECK=1 ./14-survey-links.sh first"; exit 1; }
INTERESTING=${INTERESTING:-'cross_project_duplicate_check|redcap_chart_field|auto_populate_fields|form_render_skip_logic|instance_select|auto_save_value|validation_tweaker|copy_data_on_save|redcaptcha|quota_config|public_survey_dag|vanderbilt_auto_record_generation|rename_file_upload|multilingual|paper_trail'}

for f in "$D"/*.html; do
  mods=$( { grep -oE '/modules/[A-Za-z0-9_-]+_v[0-9][^/"'"'"' ]*' "$f" | sed -E 's#/modules/##; s#_v[0-9].*##'
            grep -oE '[?&;]prefix=[A-Za-z0-9_-]+' "$f" | cut -d= -f2; } | sort -u | paste -sd, -)
  state=live
  grep -qiE 'survey (is|has been) (closed|offline|inactive)|no longer (active|available)|not active|survey has expired' "$f" && state=closed
  echo "$(basename "$f" .html)  $state  ${mods:-none}"
done | sort > "$OUT/survey-modules2.txt"

echo "surveys: $(wc -l < "$OUT/survey-modules2.txt")   live: $(grep -c ' live ' "$OUT/survey-modules2.txt")"
echo
echo "--- modules seen on survey pages (count of surveys)"
awk '{print $3}' "$OUT/survey-modules2.txt" | tr ',' '\n' | grep -v '^none$' | sort | uniq -c | sort -rn
echo
echo "--- live surveys loading a module with a finding from today"
grep ' live ' "$OUT/survey-modules2.txt" | grep -E "$INTERESTING" || echo "(none)"

echo
echo "--- surveys with module framework placeholder (external-modules-temporary-record-id)"
grep -l 'external-modules-temporary-record-id' "$D"/*.html 2>/dev/null | xargs -r -n1 basename | sed 's/\.html$//' | paste -sd' ' - || true

SIGS=${SIGS:-'check for duplicates|DupcheckExternalModule|redcapChartField|AutoSaveValue|autosave|InstanceSelect|parent_instance|g-recaptcha|recaptcha|ValidationTweaker|vtLogic|@AUTOSAVE|auto_populate|DEFAULT-FROM-PREVIOUS|quota|public_survey_dag|copy_data_on_save|module\.ajax|getModuleInstance|initializeJavascriptModuleObject'}
grep -oiE "$SIGS" "$D"/*.html 2>/dev/null | sed -E "s#^$D/##; s#\.html:# #" | sort | uniq -c > "$OUT/survey-signatures.txt"
echo
echo "--- module signatures found in survey pages (count  survey  signature)"
if [[ -s $OUT/survey-signatures.txt ]]; then cat "$OUT/survey-signatures.txt"; else echo "(none)"; fi

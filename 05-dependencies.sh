#!/usr/bin/env bash
# Collect vendor/composer/installed.json from every module and audit the dependencies.
# Needs: jq. Optional: composer (for `composer audit` against the advisory database).
# Output: $OUT/installed/, packages.txt, package-versions.txt, phpunit.txt, composer-audit.txt
set -u
source "$(dirname "$0")/common.sh"
command -v jq >/dev/null || { echo "jq is required"; exit 1; }

mkdir -p "$OUT/installed"
grep 'vendor/composer/installed\.json$' "$OUT/files.txt" > "$OUT/installed.txt"
echo "installed.json files: $(wc -l < "$OUT/installed.txt")"

# One local file per installed.json, named after its path below $BASE (slashes -> __).
while read -r u; do
  rel=${u#"$T$BASE"}; rel=${rel%/vendor/composer/installed.json}
  curl -s -m 20 "${EXTRA[@]}" -o "$OUT/installed/${rel//\//__}.json" "$u"
done < "$OUT/installed.txt"

# location package version
for f in "$OUT"/installed/*.json; do
  loc=$(basename "$f" .json)
  jq -r --arg l "$loc" '(if type=="array" then . else .packages end)[] | "\($l) \(.name) \(.version)"' "$f" 2>/dev/null \
    || echo "$loc PARSE_ERROR -" >&2
done | sort > "$OUT/packages.txt"

awk '{print $2, $3}' "$OUT/packages.txt" | sort | uniq -c | sort -rn > "$OUT/package-versions.txt"
echo "package rows: $(wc -l < "$OUT/packages.txt"), distinct package/version pairs: $(wc -l < "$OUT/package-versions.txt")"

# Dev dependencies deployed
echo "--- installed with dev dependencies"
for f in "$OUT"/installed/*.json; do
  [[ $(jq -r 'if type=="object" then .dev // empty else empty end' "$f" 2>/dev/null) == true ]] && basename "$f" .json
done | tee "$OUT/dev-installed.txt" | wc -l

# PHPUnit versions, oldest first (CVE-2017-9841: <4.8.28, 5.x <5.6.3)
echo "--- phpunit/phpunit versions"
awk '$2=="phpunit/phpunit"{print $3, $1}' "$OUT/packages.txt" | sort -V | tee "$OUT/phpunit.txt"

if command -v composer >/dev/null; then
  echo "--- composer audit"
  for f in "$OUT"/installed/*.json; do
    d=$(mktemp -d); echo '{}' > "$d/composer.json"
    jq '{packages: (if type=="array" then . else .packages end), "packages-dev": []}' "$f" > "$d/composer.lock"
    echo "=== $(basename "$f" .json)"
    (cd "$d" && COMPOSER_NO_AUDIT=0 composer audit --locked --no-interaction --no-plugins --format=plain 2>&1 \
      | grep -v -e 'plugins have been disabled' -e 'COMPOSER_ALLOW_SUPERUSER' -e 'root/super user')
    rm -rf "$d"
  done > "$OUT/composer-audit.txt"
  echo "--- advisories by package and severity (advisory hits across all module copies)"
  awk '/^Package:/{p=$2} /^Severity:/{print p, $2}' "$OUT/composer-audit.txt" | sort | uniq -c | sort -rn
  echo "see $OUT/composer-audit.txt"
else
  echo "composer not found; skipped advisory check (see $OUT/package-versions.txt)"
fi

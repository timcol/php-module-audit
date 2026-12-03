#!/usr/bin/env bash
# Summarise composer-audit.txt from 05-dependencies.sh.
#   ./06-advisories.sh                  distinct critical/high advisories, with hit counts
#   ./06-advisories.sh all              same, every severity
#   ./06-advisories.sh CVE-2017-9841    modules affected by one advisory (CVE or GHSA id)
set -u
OUT=${OUT:-audit}
F="$OUT/composer-audit.txt"
[[ -f $F ]] || { echo "$F not found; run 05-dependencies.sh first"; exit 1; }

case "${1:-}" in
  CVE-*|GHSA-*)
    awk -v id="$1" '/^=== /{m=$2} index($0, id){print m}' "$F" | sort -u
    ;;
  *)
    want=${1:-high}
    awk -v want="$want" '
      /^=== /{m=$2}
      /^Package:/{p=$2; s="unrated"; c="-"}
      /^Severity:/{s=$2}
      /^CVE:/{c=$2}
      /^Advisory ID:/{if (c=="-") c=$3}
      /^Title:/{
        sub(/^Title: /, "")
        if (want=="all" || s=="critical" || s=="high") print s " | " p " | " c " | " $0
      }' "$F" | sort | uniq -c | sort -k2,2 -k1,1rn |
      awk '{r=($2=="critical")?0:($2=="high")?1:($2=="medium")?2:($2=="low")?3:4; print r "\t" $0}' |
      sort -s -k1,1n | cut -f2-
    ;;
esac

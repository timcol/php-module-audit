#!/usr/bin/env bash
# Shared settings. Source this from the other scripts.
# Usage: T=https://target.example ./01-crawl.sh

: "${T:?set T to the target base URL, e.g. T=https://target.example}"
: "${BASE:=/modules/}"
: "${THREADS:=10}"
: "${OUT:=audit}"

# Extra curl options, e.g. CURL_OPTS="-b PHPSESSID=abc -x http://127.0.0.1:8080"
read -r -a EXTRA <<< "${CURL_OPTS:-}"

mkdir -p "$OUT"

# Print "status size url" for each URL read from stdin.
check() {
  xargs -P "$THREADS" -n 1 curl -s -m 10 "${EXTRA[@]}" -o /dev/null \
    -w '%{http_code} %{size_download} %{url_effective}\n'
}

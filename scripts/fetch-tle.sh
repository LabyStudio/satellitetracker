#!/usr/bin/env bash
# Fetches the TLE catalog for the static site (replaces the former php/catalog.php).
# Usage: scripts/fetch-tle.sh <site-dir>
#   writes <site-dir>/data/catalog.txt and refreshes <site-dir>/assets/tle/25544.txt (ISS)
set -euo pipefail
site="${1:?site dir}"
out="$site/data/catalog.txt"
mkdir -p "$site/data"

urls=(
  "https://celestrak.com/pub/TLE/catalog.txt"
  "https://celestrak.org/NORAD/elements/gp.php?SPECIAL=full-catalog&FORMAT=tle"
  "https://celestrak.org/NORAD/elements/gp.php?CATNR=25544&FORMAT=TLE"
)
# Last resort: keep serving what is currently deployed.
fallback="https://satellitetracker.net/data/catalog.txt"

is_valid_tle() {
  local f="$1"
  [ "$(wc -c < "$f")" -ge 100 ] || return 1
  grep -qi '<html' "$f" && return 1
  grep -qE '^1 +[0-9]{5}' "$f" && grep -qE '^2 +[0-9]{5}' "$f"
}

tmp="$(mktemp)"
for url in "${urls[@]}" "$fallback"; do
  if curl -fsSL --max-time 60 -A "satellitetracker.net (github actions)" -o "$tmp" "$url" && is_valid_tle "$tmp"; then
    echo "TLE source: $url ($(grep -cE '^1 ' "$tmp") objects)"
    tr -d '\r' < "$tmp" > "$out"
    break
  fi
  echo "TLE source failed: $url"
done
rm -f "$tmp"
[ -s "$out" ] || { echo "No valid TLE data from any source" >&2; exit 1; }

# Refresh the ISS file used for the initial view.
awk 'toupper($0) ~ /^ISS \(ZARYA\)[ ]*$/ { print; getline; print; getline; print; exit }' "$out" > "$site/assets/tle/25544.txt.new"
if [ -s "$site/assets/tle/25544.txt.new" ]; then mv "$site/assets/tle/25544.txt.new" "$site/assets/tle/25544.txt"; else rm -f "$site/assets/tle/25544.txt.new"; fi

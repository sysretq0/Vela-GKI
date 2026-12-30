#!/bin/bash
# Validate patches/<version>/series against its patch directory: every entry
# exists, has a .msg, is not duplicated, and every .patch file is listed.
# Usage: scripts/check-patches.sh [version ...]   (default: all versions)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=gki-common.sh
. "$ROOT/scripts/gki-common.sh"

versions=("$@")
if [ "${#versions[@]}" -eq 0 ]; then
  mapfile -t versions < <(gki_list_versions)
fi

fail=0
for version in "${versions[@]}"; do
  dir="$ROOT/patches/$version"
  series="$dir/series"
  if [ ! -f "$series" ]; then
    echo "missing $series" >&2
    fail=1
    continue
  fi
  declare -A seen=()
  declare -A listed=()
  next_assets=""
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      ''|'#'*) continue ;;
    esac
    read -r pf _subject <<< "$line"
    if [ -z "${pf:-}" ] || [ -z "${_subject:-}" ]; then
      echo "bad series line in $version (need '<patch> <subject>'): $line" >&2
      fail=1
      continue
    fi
    case "$pf" in
      *.patch) ;;
      *) echo "series entry is not a .patch file ($version): $pf" >&2; fail=1; continue ;;
    esac
    if [ -n "${seen[$pf]:-}" ]; then
      echo "duplicate series entry ($version): $pf" >&2
      fail=1
    fi
    seen[$pf]=1
    listed[$pf]=1
    [ -f "$dir/$pf" ] || { echo "series patch missing: $dir/$pf" >&2; fail=1; }
    msg="$dir/${pf%.patch}.msg"
    [ -f "$msg" ] || { echo "series patch has no .msg: $msg" >&2; fail=1; }
  done < "$series"

  for p in "$dir"/*.patch; do
    [ -e "$p" ] || continue
    base="$(basename "$p")"
    if [ -z "${listed[$base]:-}" ]; then
      echo "patch file not listed in $version series: $base" >&2
      fail=1
    fi
    [ -f "$dir/${base%.patch}.msg" ] || { echo "patch has no .msg ($version): $base" >&2; fail=1; }
  done
  next_assets="$(( $(wc -l < "$series") ))"
  echo "patch series OK ($version: $next_assets entries)"
done

if [ "$fail" -ne 0 ]; then
  exit 1
fi

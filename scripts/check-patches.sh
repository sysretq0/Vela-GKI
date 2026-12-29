#!/bin/bash
# Validate patches/series against patches/: every entry exists, has a .msg,
# is not duplicated, and every .patch file is listed.
set -euo pipefail

cd "$(dirname "$0")/.."

[ -f patches/series ] || { echo "missing patches/series" >&2; exit 1; }

fail=0
declare -A seen=()
declare -A listed=()

while IFS= read -r line || [ -n "$line" ]; do
  case "$line" in
    ''|'#'*) continue ;;
  esac
  read -r pf _subject <<< "$line"
  if [ -z "${pf:-}" ] || [ -z "${_subject:-}" ]; then
    echo "bad series line (need '<patch> <subject>'): $line" >&2
    fail=1
    continue
  fi
  case "$pf" in
    *.patch) ;;
    *) echo "series entry is not a .patch file: $pf" >&2; fail=1; continue ;;
  esac
  if [ -n "${seen[$pf]:-}" ]; then
    echo "duplicate series entry: $pf" >&2
    fail=1
  fi
  seen[$pf]=1
  listed[$pf]=1
  [ -f "patches/$pf" ] || { echo "series patch missing: patches/$pf" >&2; fail=1; }
  msg="patches/${pf%.patch}.msg"
  [ -f "$msg" ] || { echo "series patch has no .msg: $msg" >&2; fail=1; }
done < patches/series

for p in patches/*.patch; do
  [ -e "$p" ] || continue
  base="$(basename "$p")"
  if [ -z "${listed[$base]:-}" ]; then
    echo "patch file not listed in patches/series: $base" >&2
    fail=1
  fi
  [ -f "patches/${base%.patch}.msg" ] || { echo "patch has no .msg: $base" >&2; fail=1; }
done

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "patch series OK ($(wc -l < patches/series) entries)"

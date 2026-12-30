#!/bin/bash
# Verify that the built kernel .config contains every required option for the
# selected kernel version.
# Usage: GKI_VERSION=... scripts/check-config.sh <path-to-.config> [fuse_bpf] [version]
#   fuse_bpf: optional; "true" expects CONFIG_FUSE_BPF=y on 5.10, anything
#             else expects it to be disabled. Ignored on 6.1 (no FUSE_BPF).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=gki-common.sh
. "$ROOT/scripts/gki-common.sh"
gki_load_version "${3:-${GKI_VERSION:-android12-5.10}}"

CONFIG_FILE="${1:?usage: $0 <path-to-.config> [fuse_bpf] [version]}"
FUSE_BPF="${2:-false}"
LIST="$ROOT/scripts/config-assertions/$GKI_VERSION.txt"

[ -f "$LIST" ] || { echo "missing assertions file: $LIST" >&2; exit 1; }
[ -f "$CONFIG_FILE" ] || { echo "config file not found: $CONFIG_FILE" >&2; exit 1; }

missing=0
check() {
  if ! grep -qxF "$1" "$CONFIG_FILE"; then
    echo "MISSING config: $1" >&2
    missing=1
  fi
}

while IFS= read -r line; do
  case "$line" in
    '') continue ;;
    '# CONFIG_'*' is not set') ;;	# disabled-option assertion, not a comment
    '#'*) continue ;;
  esac
  check "$line"
done < "$LIST"

if [ "$KERNEL_SERIES" = "5.10" ]; then
  if [ "$FUSE_BPF" = "true" ]; then
    check 'CONFIG_FUSE_BPF=y'
  else
    check '# CONFIG_FUSE_BPF is not set'
  fi
fi

[ "$missing" -eq 0 ] || exit 1
echo "config assertions OK for $GKI_VERSION ($(awk '/^$/{next} /^#/{if ($0 !~ /^# CONFIG_.* is not set$/) next} {n++} END{print n+0}' "$LIST") checks from $(basename "$LIST"))"

#!/bin/bash
# Verify that the built kernel .config contains every required option.
# Usage: scripts/check-config.sh <path-to-.config> [fuse_bpf]
#   fuse_bpf: optional; "true" expects CONFIG_FUSE_BPF=y, anything else
#             expects it to be disabled.
set -euo pipefail

CONFIG_FILE="${1:?usage: $0 <path-to-.config> [fuse_bpf]}"
FUSE_BPF="${2:-false}"
LIST="$(dirname "$0")/config-assertions.txt"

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

if [ "$FUSE_BPF" = "true" ]; then
  check 'CONFIG_FUSE_BPF=y'
else
  check '# CONFIG_FUSE_BPF is not set'
fi

[ "$missing" -eq 0 ] || exit 1
echo "config assertions OK ($(awk '/^$/{next} /^#/{if ($0 !~ /^# CONFIG_.* is not set$/) next} {n++} END{print n+0}' "$LIST") checks from $(basename "$LIST"))"

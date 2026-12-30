#!/bin/bash
# Cheap pre-build checks run before the heavy bootstrap/build.
set -euo pipefail

cd "$(dirname "$0")/.."

for f in bootstrap-gki.sh anykernel.sh btf.fragment net.fragment features.fragment \
         scripts/check-config.sh scripts/config-assertions.txt scripts/check-patches.sh \
         scripts/check-patch-hygiene.py scripts/check-kmi.py; do
  [ -f "$f" ] || { echo "missing required file: $f" >&2; exit 1; }
done

bash -n bootstrap-gki.sh
bash -n scripts/check-config.sh
bash -n scripts/check-patches.sh
bash -n scripts/preflight.sh
python3 -m py_compile scripts/check-kmi.py scripts/check-patch-hygiene.py
rm -rf scripts/__pycache__

scripts/check-patches.sh
python3 scripts/check-patch-hygiene.py

# config assertions file must be non-empty (same counting as check-config.sh)
n=$(awk '/^$/{next} /^#/{if ($0 !~ /^# CONFIG_.* is not set$/) next} {n++} END{print n+0}' scripts/config-assertions.txt)
[ "${n:-0}" -gt 0 ] || { echo "scripts/config-assertions.txt has no assertions" >&2; exit 1; }

echo "preflight checks OK"

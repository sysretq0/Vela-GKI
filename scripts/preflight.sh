#!/bin/bash
# Cheap pre-build checks run before the heavy bootstrap/build.
set -euo pipefail

cd "$(dirname "$0")/.."

for f in bootstrap-gki.sh \
         scripts/gki-common.sh scripts/build-gki.sh scripts/verify-build.sh \
         scripts/check-config.sh scripts/check-patches.sh \
         scripts/stage-debug-kit.sh \
         scripts/check-patch-hygiene.py scripts/check-kmi.py \
         scripts/vintf-mask.py scripts/clang-kleaf.BUILD.bazel; do
  [ -f "$f" ] || { echo "missing required file: $f" >&2; exit 1; }
done

# Every version descriptor must be complete and internally consistent.
mapfile -t versions < <(for v in versions/*.conf; do basename "$v" .conf; done)
[ "${#versions[@]}" -gt 0 ] || { echo "no versions/*.conf descriptors" >&2; exit 1; }
for v in "${versions[@]}"; do
  (
    # shellcheck source=gki-common.sh
    . scripts/gki-common.sh
    gki_load_version "$v"
    for f in $FRAGMENTS; do
      [ -f "$FRAGMENT_DIR/$f" ] || { echo "missing fragment: $FRAGMENT_DIR/$f" >&2; exit 1; }
    done
    [ -f "$PATCH_DIR/series" ] || { echo "missing series for $v" >&2; exit 1; }
    [ -n "${KERNELSU_REV:-}" ] || { echo "missing KERNELSU_REV for $v" >&2; exit 1; }
    [ -n "${SUSFS_REV:-}" ] || { echo "missing SUSFS_REV for $v" >&2; exit 1; }
    [ -f "scripts/config-assertions/$v.txt" ] || {
      echo "missing config assertions: scripts/config-assertions/$v.txt" >&2; exit 1; }
    [ -f "anykernel/$v.sh" ] || {
      echo "missing AnyKernel3 script: anykernel/$v.sh" >&2; exit 1; }
    case "$BUILD_BACKEND" in
      legacy|kleaf) ;;
      *) echo "unknown BUILD_BACKEND '$BUILD_BACKEND' for $v" >&2; exit 1 ;;
    esac
  )
done

bash -n bootstrap-gki.sh
bash -n scripts/gki-common.sh
bash -n scripts/build-gki.sh
bash -n scripts/verify-build.sh
bash -n scripts/check-config.sh
bash -n scripts/check-patches.sh
bash -n scripts/stage-debug-kit.sh
bash -n scripts/preflight.sh
bash -n scripts/setup-google-clang.sh
python3 -m py_compile scripts/check-kmi.py scripts/check-patch-hygiene.py \
  scripts/vintf-mask.py
rm -rf scripts/__pycache__

scripts/check-patches.sh
python3 scripts/check-patch-hygiene.py

# Every config assertions file must be non-empty (same counting as check-config.sh).
for v in "${versions[@]}"; do
  f="scripts/config-assertions/$v.txt"
  n=$(awk '/^$/{next} /^#/{if ($0 !~ /^# CONFIG_.* is not set$/) next} {n++} END{print n+0}' "$f")
  [ "${n:-0}" -gt 0 ] || { echo "$f has no assertions" >&2; exit 1; }
done

echo "preflight checks OK (${versions[*]})"

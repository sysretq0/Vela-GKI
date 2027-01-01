#!/bin/bash
# Stage debugging metadata under out/<OUT_NAME>/debug/ after a build.
#
# Usage: GKI_VERSION=... [GKI_WORK_DIR=...] scripts/stage-debug-kit.sh
#
# Includes the built .config, symbol maps, module metadata and Kbuild/ld
# command files when present. Kleaf builds may not emit every make-style file;
# missing optional files are reported but do not fail the build.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gki-common.sh
. "$ROOT/scripts/gki-common.sh"
gki_load_version "${GKI_VERSION:-android12-5.10}"

DEBUG_DIR="$OUT_ROOT/debug"
rm -rf "$DEBUG_DIR"
mkdir -p "$DEBUG_DIR"

staged=0
copy_if_present() {
  local name="$1" src="$2"
  if [ -f "$src" ]; then
    cp -p "$src" "$DEBUG_DIR/$name"
    echo "  debug: $name"
    staged=$((staged + 1))
    return 0
  fi
  return 1
}

find_and_copy() {
  local name="$1"
  shift
  local cand
  for cand in "$@"; do
    if copy_if_present "$name" "$cand"; then
      return 0
    fi
  done
  local found
  found="$(find "$OUT_ROOT" "$WORK_ROOT/bazel-bin/common" \
    -maxdepth 5 -type f -name "$(basename "$name")" -print -quit 2>/dev/null || true)"
  if [ -n "$found" ] && copy_if_present "$name" "$found"; then
    return 0
  fi
  echo "  debug: $name not found (skipped)"
  return 0
}

# Files already staged into dist by scripts/build-gki.sh.
for f in System.map Module.symvers vmlinux.symvers kernel.release \
         modules.builtin modules.builtin.modinfo; do
  copy_if_present "$f" "$DIST_DIR/$f" || true
done

find_and_copy ".config" \
  "$OUT_ROOT/common/.config" \
  "$WORK_ROOT/out/$OUT_NAME/common/.config" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64_config/out_dir/.config"

find_and_copy "modules.order" \
  "$DIST_DIR/modules.order" \
  "$OUT_ROOT/common/modules.order" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64/modules.order"

find_and_copy ".vmlinux.cmd" \
  "$OUT_ROOT/common/.vmlinux.cmd" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64/.vmlinux.cmd"

find_and_copy ".vmlinux.o.cmd" \
  "$OUT_ROOT/common/.vmlinux.o.cmd" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64/.vmlinux.o.cmd"

find_and_copy "vmlinux.lds" \
  "$OUT_ROOT/common/arch/arm64/kernel/vmlinux.lds" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64/arch/arm64/kernel/vmlinux.lds"

# compile_commands.json is produced by some backends/tooling; include it when
# it already exists rather than generating a large file on every CI run.
find_and_copy "compile_commands.json" \
  "$OUT_ROOT/common/compile_commands.json" \
  "$WORK_ROOT/bazel-bin/common/kernel_aarch64/compile_commands.json"

echo "== debug kit: $DEBUG_DIR ($staged files)"
ls -lh "$DEBUG_DIR" | sed 's/^/  /'

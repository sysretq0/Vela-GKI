#!/bin/bash
# Verify config, KMI, artifacts and kernel release for a built version.
# Usage: GKI_VERSION=... scripts/verify-build.sh [fuse_bpf]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=gki-common.sh
. "$ROOT/scripts/gki-common.sh"
gki_load_version "${GKI_VERSION:-android12-5.10}"
FUSE_BPF="${1:-false}"

CONFIG_FILE="$OUT_ROOT/common/.config"
[ -f "$CONFIG_FILE" ] || { echo "FATAL: missing built config $CONFIG_FILE" >&2; exit 1; }
bash "$ROOT/scripts/check-config.sh" "$CONFIG_FILE" "$FUSE_BPF" "$GKI_VERSION"

SYMVERS=""
for f in "$DIST_DIR/Module.symvers" "$DIST_DIR/vmlinux.symvers"; do
  [ -s "$f" ] && { SYMVERS="$f"; break; }
done
if [ -z "$SYMVERS" ]; then
  SYMVERS="$(find "$OUT_ROOT" -type f \( -name Module.symvers -o -name vmlinux.symvers \) -size +0 -print -quit || true)"
fi
[ -n "$SYMVERS" ] || { echo "FATAL: no Module.symvers/vmlinux.symvers under $OUT_ROOT" >&2; exit 1; }
echo "KMI symbols: $SYMVERS"
ABI_PATH="$WORK_ROOT/common/$ABI_FILE"
[ -f "$ABI_PATH" ] || { echo "FATAL: missing ABI definition $ABI_PATH" >&2; exit 1; }
python3 "$ROOT/scripts/check-kmi.py" "$ABI_PATH" "$SYMVERS"

VMLINUX=""
for f in "$DIST_DIR/vmlinux" "$OUT_ROOT/common/vmlinux"; do
  [ -s "$f" ] && { VMLINUX="$f"; break; }
done
[ -n "$VMLINUX" ] || { echo "FATAL: vmlinux missing under $OUT_ROOT" >&2; exit 1; }

KREL_FILE=""
for f in "$OUT_ROOT/common/include/config/kernel.release" "$DIST_DIR/kernel.release"; do
  [ -s "$f" ] && { KREL_FILE="$f"; break; }
done
[ -n "$KREL_FILE" ] || { echo "FATAL: kernel.release missing under $OUT_ROOT" >&2; exit 1; }
KREL="$(cat "$KREL_FILE")"
echo "kernel.release: $KREL"
case "$KREL" in
  "${KERNEL_SERIES}."*-"${ANDROID_RELEASE}-${KMI_GENERATION}"*) ;;
  *) echo "ERROR: unexpected kernel release: $KREL (want ${KERNEL_SERIES}.*-${ANDROID_RELEASE}-${KMI_GENERATION}*)" >&2; exit 1 ;;
esac
case "$KREL" in
  *-dirty|*-maybe-dirty) echo "ERROR: dirty kernel release: $KREL" >&2; exit 1 ;;
esac
if [ "${VELA_GKI_RELEASE:-0}" = "1" ]; then
  case "$KREL" in
    *-Vela-GKI|*-Vela-GKI-4k) ;;
    *) echo "ERROR: release build lacks -Vela-GKI suffix: $KREL" >&2; exit 1 ;;
  esac
else
  case "$KREL" in
    *-Vela-GKI*) echo "ERROR: non-release build has -Vela-GKI suffix: $KREL" >&2; exit 1 ;;
  esac
fi
cp -f "$KREL_FILE" "$DIST_DIR/kernel.release"

OBJDUMP="$WORK_ROOT/toolchain/clang-$CLANG_VERSION/bin/llvm-objdump"
NM="$WORK_ROOT/toolchain/clang-$CLANG_VERSION/bin/llvm-nm"
"$OBJDUMP" -h "$VMLINUX" | grep -F '.BTF ' >/dev/null || {
  echo "ERROR: .BTF section missing from $VMLINUX" >&2; exit 1; }
if [ "$KERNEL_SERIES" = "5.10" ]; then
  "$NM" "$VMLINUX" | grep -E ' [A-Za-z] __stack_chk_guard$' >/dev/null || {
    echo "ERROR: __stack_chk_guard missing from $VMLINUX" >&2; exit 1; }
fi
[ -s "$DIST_DIR/Image" ] || { echo "FATAL: $DIST_DIR/Image missing" >&2; exit 1; }

echo "verify OK: $GKI_VERSION ($KREL)"

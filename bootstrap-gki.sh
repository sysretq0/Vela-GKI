#!/bin/bash
# Minimal GKI source bootstrap — replaces `repo sync` with the ~8 depth-1
# repos build/build.sh actually needs. Clang comes from
# scripts/setup-google-clang.sh (pruned), NOT from prebuilts-master/clang.
#
# Usage:
#   COMMON_BRANCH=android12-5.10-lts CLANG_VERSION=r639965 ./bootstrap-gki.sh
#
# Layout created in this directory:
#   common/ build/ configs/ tools/mkbootimg/
#   prebuilts/build-tools/ prebuilts/kernel-build-tools/
#   prebuilts/gas/linux-x86/
#   prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8/
#   toolchain/clang-$CLANG_VERSION/
#   prebuilts-master/clang/host/linux-x86/clang-$CLANG_VERSION -> toolchain/...
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

for f in btf.fragment net.fragment features.fragment patches/series \
         scripts/setup-google-clang.sh; do
  if [ ! -f "$f" ]; then
    echo "FATAL: required file missing: $f" >&2
    exit 1
  fi
done

COMMON_BRANCH="${COMMON_BRANCH:-android12-5.10-lts}"
# Pin the exact ACK commit this patch series was validated against. The branch
# tip is moving; never silently build against a different base.
COMMON_REV="${COMMON_REV:-5d61024e7d2e8ef69dfa5406dd20dc91c28b7f95}"
BUILD_REV="${BUILD_REV:-master-kernel-build-2021}"
CLANG_VERSION="${CLANG_VERSION:-r639965}"
BRAND="${BRAND:-Vela-GKI}"
AOSP_BRANCH="${AOSP_BRANCH:-main-kernel}"
GSRC="https://android.googlesource.com"

clone() { # path repo [branch]
  local path="$1" repo="$2" br="${3:-$BUILD_REV}"
  if [ -d "$path/.git" ]; then
    echo "== have $path"
    return 0
  fi
  echo "== clone $path ($repo@$br)"
  mkdir -p "$(dirname "$path")"
  git clone -q --depth=1 -b "$br" "$GSRC/$repo" "$path"
}

# 1. Kernel source (the only big repo).
clone common kernel/common "$COMMON_BRANCH"
if [ -n "$COMMON_REV" ]; then
  if ! git -C common cat-file -e "${COMMON_REV}^{commit}" 2>/dev/null; then
    if ! git -C common fetch -q --depth=1 origin "$COMMON_REV" 2>/dev/null; then
      git -C common fetch -q origin "$COMMON_REV"
    fi
  fi
  if [ "$(git -C common rev-parse HEAD)" != "$COMMON_REV" ]; then
    if [ -n "$(git -C common status --porcelain)" ]; then
      echo "FATAL: common/ has uncommitted changes; cannot pin $COMMON_REV" >&2
      exit 1
    fi
    echo "== pin common at $COMMON_REV"
    git -C common checkout -q --detach "$COMMON_REV"
  fi
  if [ "$(git -C common rev-parse HEAD)" != "$COMMON_REV" ]; then
    echo "FATAL: common HEAD is not pinned at $COMMON_REV" >&2
    exit 1
  fi
fi

# 2. Build scripts / configs / prebuilts build.sh needs.
clone build kernel/build "$BUILD_REV"
clone configs kernel/configs "$BUILD_REV"
clone tools/mkbootimg platform/system/tools/mkbootimg "$BUILD_REV"
clone prebuilts/build-tools platform/prebuilts/build-tools "$BUILD_REV"
clone prebuilts/kernel-build-tools kernel/prebuilts/build-tools "$BUILD_REV"
clone prebuilts/gas/linux-x86 platform/prebuilts/gas/linux-x86 "$BUILD_REV"
clone prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 \
      platform/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 "$BUILD_REV"

# 2b. Local patches (clang 24 KMI fix, BPF/BTF backport). Each applied patch
# is committed in `common` so the build version has no -dirty suffix.
commit_common() {
  git -C common add -A
  if [ -n "${2:-}" ] && [ -f "$2" ]; then
    git -C common -c user.name="$BRAND" -c user.email="vela-gki@localhost" \
      -c commit.gpgsign=false commit -q -m "$1" -m "$(cat "$2")"
  else
    git -C common -c user.name="$BRAND" -c user.email="vela-gki@localhost" \
      -c commit.gpgsign=false commit -q -m "$1"
  fi
}
if [ -d patches ] && [ -f patches/series ]; then
  while read -r pf subject; do
    [ -n "$pf" ] || continue
    case "$pf" in \#*) continue ;; esac
    if [ ! -e "patches/$pf" ]; then echo "missing patch $pf" >&2; exit 1; fi
    if [ ! -f "patches/${pf%.patch}.msg" ]; then
      echo "FATAL: missing patch notes for $pf (patches/${pf%.patch}.msg)" >&2
      exit 1
    fi
    if git -C common apply --check "$ROOT/patches/$pf" 2>/dev/null; then
      echo "== apply $pf"
      git -C common apply "$ROOT/patches/$pf"
      commit_common "$subject" "$ROOT/patches/${pf%.patch}.msg"
    elif git -C common apply --reverse --check "$ROOT/patches/$pf" 2>/dev/null; then
      echo "== already applied $pf"
    else
      echo "FATAL: $pf does not apply cleanly to $COMMON_REV" >&2
      exit 1
    fi
  done < patches/series
fi
if [ -n "$(git -C common status --porcelain)" ]; then
  echo "FATAL: common working tree is dirty after applying patches" >&2
  git -C common status --short >&2
  exit 1
fi

# 3. Toolchain: AOSP Clang via scripts/setup-google-clang.sh (pruned), not the manifest prebuilt.
if [ ! -x "toolchain/clang-$CLANG_VERSION/bin/clang" ]; then
  echo "== fetch clang-$CLANG_VERSION (pruned)"
  if [ ! -x scripts/setup-google-clang.sh ]; then
    echo "FATAL: scripts/setup-google-clang.sh not found." >&2
    exit 1
  fi
  CLANG_VERSION="$CLANG_VERSION" AOSP_BRANCH="$AOSP_BRANCH" \
    PRUNE_FOR_KERNEL=1 TOOLCHAIN_ROOT="$ROOT/toolchain" \
    bash scripts/setup-google-clang.sh >/dev/null
fi

# The pruned clang has no host x86_64 runtime (lib/clang/<ver>/lib was removed),
# so host tools (fixdep etc.) fail to link with --rtlib=compiler-rt. Restore
# just the host runtime dir + the gcc crt objects lld expects.
CLANG_LIB_ROOT="$ROOT/toolchain/clang-$CLANG_VERSION/lib/clang"
CLANG_VER_DIR="$(ls -d "$CLANG_LIB_ROOT"/* 2>/dev/null | head -n1 || true)"
if [ -z "$CLANG_VER_DIR" ]; then
  echo "FATAL: no lib/clang version dir under $CLANG_LIB_ROOT" >&2
  exit 1
fi
CLIB_DIR="$CLANG_VER_DIR/lib"
mkdir -p "$CLIB_DIR/x86_64-unknown-linux-gnu"
if [ ! -f "$CLIB_DIR/x86_64-unknown-linux-gnu/libclang_rt.builtins.a" ]; then
  curl -fsSL --retry 3 \
    "$GSRC/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/$AOSP_BRANCH/clang-$CLANG_VERSION/lib/clang/$(basename "$CLANG_VER_DIR")/lib/x86_64-unknown-linux-gnu.tar.gz" \
    -o /tmp/x86rt.tgz
  tar -xzf /tmp/x86rt.tgz -C "$CLIB_DIR/x86_64-unknown-linux-gnu"
fi
GCC_CRT="prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8/lib/gcc/x86_64-linux"
for f in "$GCC_CRT"/*/crtbeginS.o; do
  [ -f "$f" ] && cp "$f" "$(dirname "$f")/crtendS.o" \
    "$CLIB_DIR/x86_64-unknown-linux-gnu/" && break
done

# Expose it at the path build.config expects (relative, so build.sh's
# ROOT_DIR-relative PATH assembly works unchanged).
mkdir -p prebuilts-master/clang/host/linux-x86
ln -sfn ../../../../toolchain/clang-"$CLANG_VERSION" \
        prebuilts-master/clang/host/linux-x86/clang-"$CLANG_VERSION"

# 4. Hermetic build.sh wants `rsync` on PATH; the shim is a no-op because
#    build.sh never actually calls it. (GitHub runners ship real rsync.)
mkdir -p shim
printf '#!/bin/sh\nexit 0\n' > shim/rsync
chmod +x shim/rsync

cat > gki-local.config <<EOF
# Sourced after build.config.common, so this overrides its clang pin.
CLANG_PREBUILT_BIN=prebuilts-master/clang/host/linux-x86/clang-${CLANG_VERSION}/bin
ADDITIONAL_HOST_TOOLS="\${ADDITIONAL_HOST_TOOLS} dd ccache"
# Merge the BPF/BTF config fragment after defconfig (build.sh runs with O=\${OUT_DIR}/common).
POST_DEFCONFIG_CMDS='( cd \${KERNEL_DIR} && scripts/kconfig/merge_config.sh -m -O \${OUT_DIR} \${OUT_DIR}/.config \${ROOT_DIR}/btf.fragment \${ROOT_DIR}/net.fragment \${ROOT_DIR}/features.fragment && make O=\${OUT_DIR} ARCH=arm64 olddefconfig )'
EOF

echo
echo "Bootstrap done. Build with:"
echo "  PATH=$ROOT/shim:\$PATH \\"
echo "  BUILD_CONFIG_FRAGMENTS=gki-local.config \\"
echo "  BUILD_CONFIG=common/build.config.gki.aarch64 \\"
echo "  LTO=thin SKIP_VENDOR_BOOT=1 SKIP_EXT_MODULES=1 \\"
echo "  build/build.sh -j\$(nproc)"

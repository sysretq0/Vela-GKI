#!/bin/bash
# Vela-GKI source bootstrap for both build backends.
#
#   GKI_VERSION=android12-5.10 ./bootstrap-gki.sh   # legacy build/build.sh
#   GKI_VERSION=android14-6.1  ./bootstrap-gki.sh   # Kleaf (Bazel)
#
# Clones only the repositories the selected backend needs (depth-1 git
# clones, no repo sync), pins kernel/common to its descriptor commit, applies
# the version's patch series as commits, and provisions the pruned AOSP Clang
# (plus the NDK sysroot for Kleaf) without shipping full prebuilt checkouts.
#
# Environment:
#   GKI_VERSION   version descriptor (default: android12-5.10)
#   GKI_WORK_DIR  workspace root for cloned sources/out (default: repo root)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/gki-common.sh
. "$ROOT/scripts/gki-common.sh"

gki_load_version "${GKI_VERSION:-android12-5.10}"

if [ "$#" -gt 0 ]; then
  echo "usage: $0" >&2
  exit 2
fi

for f in "$ROOT/scripts/setup-google-clang.sh" "$PATCH_DIR/series"; do
  [ -f "$f" ] || { echo "FATAL: required file missing: $f" >&2; exit 1; }
done
for f in $FRAGMENTS; do
  [ -f "$FRAGMENT_DIR/$f" ] || {
    echo "FATAL: missing fragment $FRAGMENT_DIR/$f" >&2
    exit 1
  }
done

mkdir -p "$WORK_ROOT"
cd "$WORK_ROOT"

GSRC="https://android.googlesource.com"
BRAND="${BRAND:-Vela-GKI}"

clone() { # path repo [branch] [depth]
  local path="$1" repo="$2" br="${3:-}" depth="${4:-1}"
  if [ -d "$path/.git" ]; then
    echo "== have $path"
    return 0
  fi
  echo "== clone $path ($repo${br:+@$br}, depth $depth)"
  mkdir -p "$(dirname "$path")"
  if [ -n "$br" ]; then
    git clone -q --depth="$depth" -b "$br" "$GSRC/$repo" "$path"
  else
    git clone -q --depth="$depth" "$GSRC/$repo" "$path"
  fi
}

clone_sparse() { # path repo branch sparse_path...
  local path="$1" repo="$2" br="$3"
  shift 3
  if [ -d "$path/.git" ]; then
    echo "== have $path"
    return 0
  fi
  echo "== clone $path ($repo@$br, sparse: $*)"
  mkdir -p "$(dirname "$path")"
  if git clone -q --depth=1 --filter=blob:none --sparse -b "$br" "$GSRC/$repo" "$path"; then
    git -C "$path" sparse-checkout set "$@"
  else
    echo "== partial clone unavailable for $repo; falling back to full shallow clone" >&2
    rm -rf "$path"
    mkdir -p "$(dirname "$path")"
    git clone -q --depth=1 -b "$br" "$GSRC/$repo" "$path"
  fi
}

commit_repo() { # repo_dir subject msg_file
  local repo="$1" subject="$2" msg="${3:-}"
  git -C "$repo" add -A
  if [ -n "$msg" ] && [ -f "$msg" ]; then
    git -C "$repo" -c user.name="$BRAND" -c user.email="vela-gki@localhost" \
      -c commit.gpgsign=false commit -q -m "$subject" -m "$(cat "$msg")"
  else
    git -C "$repo" -c user.name="$BRAND" -c user.email="vela-gki@localhost" \
      -c commit.gpgsign=false commit -q -m "$subject"
  fi
}

clone_common() {
  clone common kernel/common "$COMMON_BRANCH"
  if [ -n "$COMMON_REV" ]; then
    if ! git -C common cat-file -e "${COMMON_REV}^{commit}" 2>/dev/null; then
      if ! git -C common fetch -q --depth=1 origin "$COMMON_REV" 2>/dev/null; then
        git -C common fetch -q origin "$COMMON_REV"
      fi
    fi
    if [ "$(git -C common rev-parse HEAD)" != "$COMMON_REV" ]; then
      if git -C common merge-base --is-ancestor "$COMMON_REV" HEAD 2>/dev/null; then
        echo "== common already on ${COMMON_REV:0:12} + Vela patches"
      else
        if [ -n "$(git -C common status --porcelain --untracked-files=no)" ]; then
          echo "FATAL: common/ has uncommitted changes; cannot pin $COMMON_REV" >&2
          exit 1
        fi
        echo "== pin common at $COMMON_REV"
        git -C common checkout -q --detach "$COMMON_REV"
      fi
    fi
    if [ "$(git -C common rev-parse HEAD)" != "$COMMON_REV" ] && \
       ! git -C common merge-base --is-ancestor "$COMMON_REV" HEAD 2>/dev/null; then
      echo "FATAL: common HEAD is not pinned at $COMMON_REV" >&2
      exit 1
    fi
  fi
}

apply_common_series() {
  local pf subject
  while read -r pf subject; do
    [ -n "$pf" ] || continue
    case "$pf" in \#*) continue ;; esac
    if [ ! -e "$PATCH_DIR/$pf" ]; then echo "missing patch $PATCH_DIR/$pf" >&2; exit 1; fi
    if [ ! -f "$PATCH_DIR/${pf%.patch}.msg" ]; then
      echo "FATAL: missing patch notes for $pf ($PATCH_DIR/${pf%.patch}.msg)" >&2
      exit 1
    fi
    if git -C common apply --check "$PATCH_DIR/$pf" 2>/dev/null; then
      echo "== apply $pf"
      git -C common apply "$PATCH_DIR/$pf"
      commit_repo common "$subject" "$PATCH_DIR/${pf%.patch}.msg"
    elif git -C common apply --reverse --check "$PATCH_DIR/$pf" 2>/dev/null; then
      echo "== already applied $pf"
    else
      echo "FATAL: $pf does not apply cleanly to $COMMON_REV" >&2
      exit 1
    fi
  done < "$PATCH_DIR/series"
  if [ -n "$(git -C common status --porcelain --untracked-files=no)" ]; then
    echo "FATAL: common working tree is dirty after applying patches" >&2
    git -C common status --short >&2
    exit 1
  fi
}

apply_repo_patch() { # repo_dir patch msg
  local repo="$1" patch="$2" msg="$3"
  if git -C "$repo" apply --reverse --check "$patch" 2>/dev/null; then
    echo "== already applied $(basename "$patch") in $repo"
    return 0
  fi
  if ! git -C "$repo" apply --check "$patch" 2>/dev/null; then
    echo "FATAL: $(basename "$patch") does not apply cleanly to $repo" >&2
    exit 1
  fi
  echo "== apply $(basename "$patch") in $repo"
  git -C "$repo" apply "$patch"
  commit_repo "$repo" "$(sed -n '1p' "$msg")" "$msg"
}

prepare_kernelsu() {
  local repo="${KERNELSU_REPO:-https://github.com/sysretq0/KernelSU.git}"
  local rev="${KERNELSU_REV:-}"
  local dir="$WORK_ROOT/KernelSU"
  if [ -z "$rev" ]; then
    echo "FATAL: KERNELSU_REV is not set for $GKI_VERSION" >&2
    exit 1
  fi
  if [ ! -d "$dir/.git" ]; then
    echo "== clone KernelSU ($repo, blobless sparse)"
    git clone -q --filter=blob:none --no-checkout --sparse "$repo" "$dir"
    git -C "$dir" sparse-checkout set kernel uapi
  fi
  if ! git -C "$dir" cat-file -e "${rev}^{commit}" 2>/dev/null; then
    echo "== fetch KernelSU $rev"
    git -C "$dir" fetch -q --filter=blob:none origin "$rev"
  fi
  git -C "$dir" checkout -q --detach "$rev"
  (
    cd "$WORK_ROOT"
    sh "$dir/kernel/setup.sh" --copy --no-update "$rev"
  )
  git -C common add -A
  if git -C common diff --cached --quiet; then
    echo "== KernelSU already integrated"
  else
    commit_repo common "kernelsu: import sysretq0/KernelSU@${rev:0:12}" ""
  fi
  if [ -n "$(git -C common status --porcelain --untracked-files=no)" ]; then
    echo "FATAL: common working tree is dirty after KernelSU setup" >&2
    git -C common status --short >&2
    exit 1
  fi
}

prepare_susfs() {
  local repo="${SUSFS_REPO:-https://github.com/sysretq0/susfs4ksu.git}"
  local rev="${SUSFS_REV:-}"
  local dir="$WORK_ROOT/susfs4ksu"
  local series="gki-${ANDROID_RELEASE}-${KERNEL_SERIES}"
  if [ -z "$rev" ]; then
    echo "FATAL: SUSFS_REV is not set for $GKI_VERSION" >&2
    exit 1
  fi
  if [ ! -d "$dir/.git" ]; then
    echo "== clone SUSFS ($repo, blobless)"
    git clone -q --filter=blob:none --no-checkout "$repo" "$dir"
  fi
  if ! git -C "$dir" cat-file -e "${rev}^{commit}" 2>/dev/null; then
    echo "== fetch SUSFS $rev"
    git -C "$dir" fetch -q --filter=blob:none origin "$rev"
  fi
  git -C "$dir" checkout -q --detach "$rev"
  sh "$dir/setup.sh" --copy --no-update --root "$WORK_ROOT/common" --series "$series"
  git -C common add -A
  if git -C common diff --cached --quiet; then
    echo "== SUSFS already integrated"
  else
    commit_repo common "susfs: import sysretq0/susfs4ksu@${rev:0:12} ($series)" ""
  fi
  if [ -n "$(git -C common status --porcelain --untracked-files=no)" ]; then
    echo "FATAL: common working tree is dirty after SUSFS setup" >&2
    git -C common status --short >&2
    exit 1
  fi
}

prepare_vintf_mask() {
  local dest="$WORK_ROOT/common/kernel/vela-vintf-mask.list"
  local tmp
  tmp="$(mktemp)"
  echo "== VINTF mask ($GKI_VERSION)"
  python3 "$ROOT/scripts/vintf-mask.py" --version "$GKI_VERSION" \
    --output "$tmp"
  if ! cmp -s "$tmp" "$dest"; then
    cp "$tmp" "$dest"
    git -C common add kernel/vela-vintf-mask.list
    commit_repo common "vintf: update masked kernel configs for $GKI_VERSION" ""
  fi
  rm -f "$tmp"
}

provision_clang() {
  if [ ! -x "$WORK_ROOT/toolchain/clang-$CLANG_VERSION/bin/clang" ]; then
    echo "== fetch clang-$CLANG_VERSION (pruned)"
    if [ "${KLEAF_BZLMOD:-0}" = "1" ]; then
      KEEP_CLANG_DEV=1 CLANG_VERSION="$CLANG_VERSION" AOSP_BRANCH="$CLANG_AOSP_BRANCH" \
        PRUNE_FOR_KERNEL=1 TOOLCHAIN_ROOT="$WORK_ROOT/toolchain" \
        bash "$ROOT/scripts/setup-google-clang.sh" >/dev/null
    else
      CLANG_VERSION="$CLANG_VERSION" AOSP_BRANCH="$CLANG_AOSP_BRANCH" \
        PRUNE_FOR_KERNEL=1 TOOLCHAIN_ROOT="$WORK_ROOT/toolchain" \
        bash "$ROOT/scripts/setup-google-clang.sh" >/dev/null
    fi
  fi
  # The pruned clang has no host x86_64 runtime (lib/clang/<ver>/lib was removed),
  # so host tools (fixdep etc.) fail to link with --rtlib=compiler-rt. Restore
  # just the host runtime dir + the gcc crt objects lld expects.
  local clang_lib_root="$WORK_ROOT/toolchain/clang-$CLANG_VERSION/lib/clang"
  local clang_ver_dir
  clang_ver_dir="$(ls -d "$clang_lib_root"/* 2>/dev/null | head -n1 || true)"
  if [ -z "$clang_ver_dir" ]; then
    echo "FATAL: no lib/clang version dir under $clang_lib_root" >&2
    exit 1
  fi
  local clib_dir="$clang_ver_dir/lib"
  mkdir -p "$clib_dir/x86_64-unknown-linux-gnu"
  if [ ! -f "$clib_dir/x86_64-unknown-linux-gnu/libclang_rt.builtins.a" ]; then
    curl -fsSL --retry 3 \
      "$GSRC/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/$CLANG_AOSP_BRANCH/clang-$CLANG_VERSION/lib/clang/$(basename "$clang_ver_dir")/lib/x86_64-unknown-linux-gnu.tar.gz" \
      -o /tmp/x86rt.tgz
    tar -xzf /tmp/x86rt.tgz -C "$clib_dir/x86_64-unknown-linux-gnu"
    rm -f /tmp/x86rt.tgz
  fi
  local gcc_crt="$WORK_ROOT/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8/lib/gcc/x86_64-linux"
  local f
  for f in "$gcc_crt"/*/crtbeginS.o; do
    [ -f "$f" ] && cp "$f" "$(dirname "$f")/crtendS.o" \
      "$clib_dir/x86_64-unknown-linux-gnu/" && break
  done

  # Clang's Kconfig link test (scripts/cc-can-link.sh) compiles a userspace
  # test with --target=aarch64-linux-android<API> and links it, so it needs
  # the target runtime in the triple-specific resource dir. Restore the two
  # archives (builtins + libunwind) that pruning removed.
  local ver_name triple_dir
  ver_name="$(basename "$clang_ver_dir")"
  triple_dir="$clang_ver_dir/lib/aarch64-unknown-linux-android${NDK_API:-31}"
  mkdir -p "$triple_dir"
  if [ ! -f "$triple_dir/libclang_rt.builtins.a" ]; then
    curl -fsSL --retry 3 \
      "$GSRC/platform/prebuilts/clang/host/linux-x86/+/refs/heads/$CLANG_AOSP_BRANCH/clang-$CLANG_VERSION/lib/clang/$ver_name/lib/linux/libclang_rt.builtins-aarch64-android.a?format=TEXT" \
      | base64 -d > "$triple_dir/libclang_rt.builtins.a"
  fi
  if [ ! -f "$triple_dir/libunwind.a" ]; then
    curl -fsSL --retry 3 \
      "$GSRC/platform/prebuilts/clang/host/linux-x86/+/refs/heads/$CLANG_AOSP_BRANCH/clang-$CLANG_VERSION/lib/clang/$ver_name/lib/linux/aarch64/libunwind.a?format=TEXT" \
      | base64 -d > "$triple_dir/libunwind.a"
  fi

  # Use the Bazel 6 compatible BUILD.bazel for the legacy/Kleaf clang
  # package. The 6.12 bzlmod workspace uses Bazel 8 and its stock r536225
  # archive already ships a compatible BUILD.bazel.
  if [ "${KLEAF_BZLMOD:-0}" != "1" ]; then
    cp "$ROOT/scripts/clang-kleaf.BUILD.bazel" \
       "$WORK_ROOT/toolchain/clang-$CLANG_VERSION/BUILD.bazel"
  fi
}

if [ "$BUILD_BACKEND" = "legacy" ]; then
  # ---------------------------------------------------------------------------
  # 5.10 / legacy build/build.sh workspace
  # ---------------------------------------------------------------------------
  clone_common

  # Build scripts / configs / prebuilts build.sh needs.
  clone build kernel/build "$TOOLS_BRANCH"
  clone configs kernel/configs "$TOOLS_BRANCH"
  clone tools/mkbootimg platform/system/tools/mkbootimg "$TOOLS_BRANCH"
  clone prebuilts/build-tools platform/prebuilts/build-tools "$TOOLS_BRANCH"
  clone prebuilts/kernel-build-tools kernel/prebuilts/build-tools "$TOOLS_BRANCH"
  clone prebuilts/gas/linux-x86 platform/prebuilts/gas/linux-x86 "$TOOLS_BRANCH"
  clone prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 \
        platform/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 "$TOOLS_BRANCH"

  apply_common_series
  prepare_kernelsu
  prepare_susfs
  prepare_vintf_mask
  provision_clang

  # Expose it at the path build.config expects (relative, so build.sh's
  # ROOT_DIR-relative PATH assembly works unchanged).
  mkdir -p prebuilts-master/clang/host/linux-x86
  ln -sfn ../../../../toolchain/clang-"$CLANG_VERSION" \
          prebuilts-master/clang/host/linux-x86/clang-"$CLANG_VERSION"

  # Hermetic build.sh wants `rsync` on PATH; the shim is a no-op because
  # build.sh never actually calls it. (GitHub runners ship real rsync.)
  mkdir -p shim
  printf '#!/bin/sh\nexit 0\n' > shim/rsync
  chmod +x shim/rsync

  frag_files=""
  for f in $FRAGMENTS; do
    frag_files="$frag_files $FRAGMENT_DIR/$f"
  done

  cat > gki-local.config <<EOF
# Sourced after build.config.common, so this overrides its clang pin.
CLANG_PREBUILT_BIN=prebuilts-master/clang/host/linux-x86/clang-${CLANG_VERSION}/bin
ADDITIONAL_HOST_TOOLS="\${ADDITIONAL_HOST_TOOLS} dd ccache"
# Merge the Vela config fragments after defconfig (build.sh runs with O=\${OUT_DIR}/common).
POST_DEFCONFIG_CMDS='( cd \${KERNEL_DIR} && scripts/kconfig/merge_config.sh -m -O \${OUT_DIR} \${OUT_DIR}/.config${frag_files} && make O=\${OUT_DIR} ARCH=arm64 olddefconfig )'
EOF

  cat <<EOF

Bootstrap done ($GKI_VERSION, legacy build.sh). Build with:
  GKI_VERSION=$GKI_VERSION ./scripts/build-gki.sh
EOF
  exit 0
fi

# -----------------------------------------------------------------------------
# Kleaf (Bazel) workspace — 6.1 WORKSPACE or 6.12 bzlmod
# -----------------------------------------------------------------------------
# Same shallow-clone bootstrap style as 5.10; no repo sync. The repo manifest's
# linkfiles plus the selected prebuilt repositories are materialised directly.
clone_common
clone build/kernel kernel/build "$KLEAF_BUILD_BRANCH"

if [ "${KLEAF_BZLMOD:-0}" = "1" ]; then
  # Android 16 / 6.12 manifest: bzlmod workspace links (no kernel/configs,
  # WORKSPACE, build/config.sh, or prebuilts/bazel project).
  mkdir -p build tools
  ln -sfn ../build/kernel/kleaf/bazel.sh tools/bazel
  ln -sfn build/kernel/kleaf/bzlmod/bazel.MODULE.bazel MODULE.bazel
  ln -sfn build/kernel/kleaf/bzlmod/bazel.WORKSPACE.bzlmod WORKSPACE.bzlmod
  ln -sfn common/.bazelignore .bazelignore

  # bzlmod local overrides + Kleaf tool/prebuilt repos used by
  # //common:kernel_aarch64 on main-kernel-2025.
  clone prebuilts/build-tools platform/prebuilts/build-tools "$KLEAF_BUILD_BRANCH"
  clone prebuilts/clang-tools platform/prebuilts/clang-tools "${CLANG_TOOLS_BRANCH:-$KLEAF_BUILD_BRANCH}"
  clone prebuilts/kernel-build-tools kernel/prebuilts/build-tools "$KLEAF_BUILD_BRANCH"
  clone prebuilts/jdk/jdk11 platform/prebuilts/jdk/jdk11 "$KLEAF_BUILD_BRANCH"
  clone prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 \
        platform/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 "$KLEAF_BUILD_BRANCH"
  clone tools/mkbootimg platform/system/tools/mkbootimg "$KLEAF_BUILD_BRANCH"
  # Rust toolchain is real on 6.12 (Rust kernel + rust_binder.ko). The repo
  # contains several prebuilts; only the RUSTC_VERSION package is needed.
  clone_sparse prebuilts/rust platform/prebuilts/rust "$KLEAF_BUILD_BRANCH" \
        linux-x86/"${RUSTC_VERSION:-1.82.0.p2}"

  clone external/python/absl-py platform/external/python/absl-py "$KLEAF_BUILD_BRANCH"
  clone external/bazel-contrib-bazel_features platform/external/bazel-contrib-bazel_features "$KLEAF_BUILD_BRANCH"
  clone external/bazel-skylib platform/external/bazel-skylib "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-bazel-central-registry platform/external/bazelbuild-bazel-central-registry "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-platforms platform/external/bazelbuild-platforms "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_cc platform/external/bazelbuild-rules_cc "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_license platform/external/bazelbuild-rules_license "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_pkg platform/external/bazelbuild-rules_pkg "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_python platform/external/bazelbuild-rules_python "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_rust platform/external/bazelbuild-rules_rust "$KLEAF_BUILD_BRANCH"
  clone external/bazelbuild-rules_shell platform/external/bazelbuild-rules_shell "$KLEAF_BUILD_BRANCH"
  clone external/lz4 platform/external/lz4 "$KLEAF_BUILD_BRANCH"
  clone external/pigz platform/external/pigz "$KLEAF_BUILD_BRANCH"
  clone external/toybox platform/external/toybox "$KLEAF_BUILD_BRANCH"
  clone external/zlib platform/external/zlib "$KLEAF_BUILD_BRANCH"
  clone external/zopfli platform/external/zopfli "$KLEAF_BUILD_BRANCH"
  clone external/libcap platform/external/libcap "$KLEAF_BUILD_BRANCH"
  clone external/libcap-ng platform/external/libcap-ng "$KLEAF_BUILD_BRANCH"
  clone external/googletest platform/external/googletest "$KLEAF_BUILD_BRANCH"
  clone external/rust/android-crates-io platform/external/rust/android-crates-io "$KLEAF_BUILD_BRANCH"
  clone external/rust/crates/smoltcp platform/external/rust/crates/smoltcp "$KLEAF_BUILD_BRANCH"
  clone external/rust/crates/zune-inflate platform/external/rust/crates/zune-inflate "$KLEAF_BUILD_BRANCH"
  clone bootable/libbootloader platform/bootable/libbootloader gbl-android16
else
  # Manifest linkfiles at the workspace root (6.1 WORKSPACE-style Kleaf).
  mkdir -p build tools
  ln -sfn ../build/kernel/kleaf/bazel.sh tools/bazel
  ln -sfn build/kernel/kleaf/bazel.WORKSPACE WORKSPACE
  ln -sfn kernel/config.sh build/config.sh
  ln -sfn kernel/build_test.sh build/build_test.sh
  ln -sfn kernel/multi-switcher.sh build/multi-switcher.sh
  ln -sfn kernel/abi build/abi
  ln -sfn kernel/static_analysis build/static_analysis

  # Minimal Kleaf workspace dependencies (repo manifest subset; no common-modules
  # or device targets, which //common:kernel_aarch64 does not need).
  clone kernel/configs kernel/configs "$KLEAF_BUILD_BRANCH"
  clone build/bazel_common_rules platform/build/bazel_common_rules "$KLEAF_BUILD_BRANCH"
  clone external/bazel-skylib platform/external/bazel-skylib "$KLEAF_BUILD_BRANCH"
  clone external/stardoc platform/external/stardoc "$KLEAF_BUILD_BRANCH"
  clone external/python/absl-py platform/external/python/absl-py "$KLEAF_BUILD_BRANCH"
  clone prebuilts/build-tools platform/prebuilts/build-tools "$KLEAF_BUILD_BRANCH"
  # prebuilts/clang-tools only supplies bindgen for Rust builds; common 6.1
  # kernel_aarch64 has no Rust toolchain, so skip that multi-hundred-MB clone.
  clone prebuilts/kernel-build-tools kernel/prebuilts/build-tools "$KLEAF_BUILD_BRANCH"
  clone prebuilts/bazel/linux-x86_64 platform/prebuilts/bazel/linux-x86_64 "$KLEAF_BUILD_BRANCH"
  clone prebuilts/jdk/jdk11 platform/prebuilts/jdk/jdk11 "$KLEAF_BUILD_BRANCH"

  # gcc crt objects are needed by the clang host runtime restore below.
  clone prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 \
        platform/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 "$KLEAF_BUILD_BRANCH"
fi

apply_common_series
prepare_kernelsu
prepare_susfs
prepare_vintf_mask

# kernel/build local patch (NDK r26 paths).
ws_patch_dir="$PATCH_DIR/workspace/kernel-build"
if [ -d "$ws_patch_dir" ]; then
  for pf in "$ws_patch_dir"/*.patch; do
    [ -f "$pf" ] || continue
    msg="${pf%.patch}.msg"
    [ -f "$msg" ] || { echo "FATAL: missing msg for $pf" >&2; exit 1; }
    apply_repo_patch build/kernel "$pf" "$msg"
  done
fi

provision_clang

# Kleaf resolves clang from prebuilts/clang/host/linux-x86/clang-<version>,
# and loads its toolchain definitions from the sibling kleaf/ package.
CLANG_PREBUILT_DIR="prebuilts/clang/host/linux-x86"
mkdir -p "$CLANG_PREBUILT_DIR"
ln -sfn "../../../../toolchain/clang-$CLANG_VERSION" \
        "$CLANG_PREBUILT_DIR/clang-$CLANG_VERSION"
if [ ! -f "$CLANG_PREBUILT_DIR/kleaf/versions.bzl" ]; then
  echo "== fetch Kleaf clang toolchain definitions"
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  curl -fsSL --retry 3 \
    "$GSRC/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/$KLEAF_BUILD_BRANCH/kleaf.tar.gz" \
    -o "$TMP/kleaf.tgz"
  mkdir -p "$CLANG_PREBUILT_DIR/kleaf"
  tar -xzf "$TMP/kleaf.tgz" -C "$CLANG_PREBUILT_DIR/kleaf"
  cat > "$CLANG_PREBUILT_DIR/kleaf/versions.bzl" <<EOF
# Generated by Vela-GKI bootstrap-gki.sh: register the selected AOSP Clang
# release so Kleaf's versioned toolchains resolve it.
"""List of clang versions supported by Kleaf."""

VERSIONS = [
    # keep sorted
    "$CLANG_VERSION",
]
EOF
  rm -rf "$TMP"
  trap - EXIT
fi

# Latest stable NDK sysroot (only the sysroot subtree is needed by Kleaf's
# hermetic tools tarball; avoids cloning the multi-GB NDK repository).
NDK_DIR="$WORK_ROOT/prebuilts/ndk-$NDK_VERSION"
NDK_SYSROOT_REL="toolchains/llvm/prebuilt/linux-x86_64/sysroot"
if [ ! -d "$NDK_DIR/$NDK_SYSROOT_REL/usr" ]; then
  echo "== fetch NDK $NDK_VERSION sysroot"
  rm -rf "$NDK_DIR"
  mkdir -p "$NDK_DIR/$NDK_SYSROOT_REL"
  curl -fsSL --retry 3 \
    "$GSRC/toolchain/prebuilts/ndk/$NDK_VERSION/+archive/${NDK_REV:-refs/heads/main}/$NDK_SYSROOT_REL.tar.gz" \
    -o /tmp/ndk-sysroot.tgz
  tar -xzf /tmp/ndk-sysroot.tgz -C "$NDK_DIR/$NDK_SYSROOT_REL"
  rm -f /tmp/ndk-sysroot.tgz
fi

# Minimal manifest for Kleaf --config=stamp (SCM version / SOURCE_DATE_EPOCH):
# only common/ contributes the kernel localversion.
cat > vela-manifest.xml <<'EOF'
<manifest>
  <remote name="aosp" fetch=".." />
  <project path="common" name="kernel/common" />
</manifest>
EOF

if [ -n "$(git -C common status --porcelain --untracked-files=no)" ]; then
  echo "FATAL: common working tree is dirty after applying patches" >&2
  git -C common status --short >&2
  exit 1
fi

cat <<EOF

Bootstrap done ($GKI_VERSION, Kleaf${KLEAF_BZLMOD:+, bzlmod}).
  clang:   $CLANG_VERSION (slim)
  ndk:     $NDK_VERSION sysroot
  kmi:     generation $KMI_GENERATION ($ABI_FILE)
Build with:
  GKI_VERSION=$GKI_VERSION ./scripts/build-gki.sh
EOF

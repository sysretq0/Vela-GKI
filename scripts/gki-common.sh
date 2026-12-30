#!/bin/bash
# Shared helpers for Vela-GKI scripts. Source this file, then call
# gki_load_version [version].

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSIONS_DIR="$REPO_ROOT/versions"

gki_list_versions() {
  local f
  for f in "$VERSIONS_DIR"/*.conf; do
    [ -f "$f" ] || continue
    basename "$f" .conf
  done
}

gki_version_is_known() {
  [ -f "$VERSIONS_DIR/${1}.conf" ]
}

gki_load_version() {
  local requested="${1:-${GKI_VERSION:-android12-5.10}}"
  if ! gki_version_is_known "$requested"; then
    echo "FATAL: unknown GKI_VERSION '$requested' (known: $(gki_list_versions | tr '\n' ' '))" >&2
    return 1
  fi
  # shellcheck disable=SC1090
  . "$VERSIONS_DIR/${requested}.conf"
  WORK_ROOT="${GKI_WORK_DIR:-$REPO_ROOT}"
  FRAGMENT_DIR="$REPO_ROOT/fragments/$GKI_VERSION"
  PATCH_DIR="$REPO_ROOT/patches/$GKI_VERSION"
  OUT_ROOT="$WORK_ROOT/out/$OUT_NAME"
  DIST_DIR="$OUT_ROOT/dist"
}

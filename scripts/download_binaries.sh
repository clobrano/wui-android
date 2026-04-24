#!/usr/bin/env bash
# Downloads Taskwarrior 3.x binaries and all required shared libraries from
# the Termux package repository and places them into the Flutter asset tree.
#
# Run from the repo root: bash scripts/download_binaries.sh

set -euo pipefail

REPO="https://packages.termux.dev/apt/termux-main"
ASSETS_DIR="assets/binaries"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Android system libs that are always present — do not bundle these.
SKIP_SYSTEM_LIBS=(libdl.so libc.so libm.so libz.so liblog.so libandroid.so)

is_system_lib() {
  local name="$1"
  for s in "${SKIP_SYSTEM_LIBS[@]}"; do
    [[ "$name" == "$s" ]] && return 0
  done
  return 1
}

resolve_pkg_url() {
  local pkg="$1" arch="$2"
  curl -sf "$REPO/dists/stable/main/binary-$arch/Packages" | \
    awk -v pkg="$pkg" '/^Package: /{cur=$2} cur==pkg && /^Filename:/{print $2; exit}'
}

download_pkg() {
  local pkg="$1" arch="$2" dest="$3"
  echo "    Resolving $pkg ($arch)..."
  local path
  path=$(resolve_pkg_url "$pkg" "$arch")
  if [[ -z "$path" ]]; then
    echo "    WARNING: could not resolve $pkg for $arch, skipping"
    return
  fi
  local deb="$dest/${pkg}.deb"
  echo "    Downloading $path..."
  curl -sfL -o "$deb" "$REPO/$path"
}

extract_debs() {
  local deb_dir="$1" extract_to="$2"
  for deb in "$deb_dir"/*.deb; do
    [[ -f "$deb" ]] || continue
    local work="$TMP/work_$$"
    mkdir -p "$work"
    ar x "$deb" --output="$work" 2>/dev/null || (cd "$work" && ar x "$deb")
    local data
    data=$(ls "$work"/data.tar.* 2>/dev/null | head -1)
    if [[ -n "$data" ]]; then
      tar xf "$data" -C "$extract_to" 2>/dev/null || true
    fi
    rm -rf "$work"
  done
}

process_abi() {
  local abi="$1" arch="$2"
  echo ""
  echo "=== $abi ($arch) ==="

  local deb_dir="$TMP/debs_$arch"
  local extract_root="$TMP/root_$arch"
  local out="$ASSETS_DIR/$abi"
  mkdir -p "$deb_dir" "$extract_root" "$out"

  # Core packages (hardcoded URLs from prior Packages index fetch)
  if [[ "$arch" == "aarch64" ]]; then
    curl -sfL -o "$deb_dir/taskwarrior.deb" "$REPO/pool/main/t/taskwarrior/taskwarrior_3.4.2-2_aarch64.deb"
    curl -sfL -o "$deb_dir/libcxx.deb"      "$REPO/pool/main/libc/libc++/libc++_29_aarch64.deb"
    curl -sfL -o "$deb_dir/libglob.deb"     "$REPO/pool/main/liba/libandroid-glob/libandroid-glob_0.6-3_aarch64.deb"
    curl -sfL -o "$deb_dir/libgnutls.deb"   "$REPO/pool/main/libg/libgnutls/libgnutls_3.8.11_aarch64.deb"
    curl -sfL -o "$deb_dir/libuuid.deb"     "$REPO/pool/main/libu/libuuid/libuuid_2.41.3_aarch64.deb"
  else
    curl -sfL -o "$deb_dir/taskwarrior.deb" "$REPO/pool/main/t/taskwarrior/taskwarrior_3.4.2-2_arm.deb"
    curl -sfL -o "$deb_dir/libcxx.deb"      "$REPO/pool/main/libc/libc++/libc++_29_arm.deb"
    curl -sfL -o "$deb_dir/libglob.deb"     "$REPO/pool/main/liba/libandroid-glob/libandroid-glob_0.6-3_arm.deb"
    curl -sfL -o "$deb_dir/libgnutls.deb"   "$REPO/pool/main/libg/libgnutls/libgnutls_3.8.11_arm.deb"
    curl -sfL -o "$deb_dir/libuuid.deb"     "$REPO/pool/main/libu/libuuid/libuuid_2.41.3_arm.deb"
  fi

  # Transitive deps (resolved from Packages index at runtime)
  for pkg in libandroid-posix-semaphore libgmp libnettle libidn2 libunbound libunistring; do
    download_pkg "$pkg" "$arch" "$deb_dir" || true
  done

  echo "  Extracting all packages..."
  extract_debs "$deb_dir" "$extract_root"

  # Copy the task binary
  local task_bin
  task_bin=$(find "$extract_root" -type f -name "task" ! -name "*.task" 2>/dev/null | head -1)
  if [[ -z "$task_bin" ]]; then
    echo "  ERROR: task binary not found!" >&2
    ls "$extract_root" || true
    exit 1
  fi
  cp "$task_bin" "$out/task"
  chmod 755 "$out/task"
  echo "  Copied: task  ($(du -sh "$out/task" | cut -f1))"

  # Copy all .so files, skip system-provided ones
  find "$extract_root" -type f \( -name "*.so" -o -name "*.so.*" \) | sort | while read -r so; do
    local name
    name=$(basename "$so")
    is_system_lib "$name" && continue
    cp "$so" "$out/$name"
    echo "  Copied: $name  ($(du -sh "$out/$name" | cut -f1))"
  done

  echo "  --- $abi done ---"
}

process_abi "arm64-v8a"   "aarch64"
process_abi "armeabi-v7a" "arm"

echo ""
echo "=== Summary ==="
echo "arm64-v8a:"
ls -lh "$ASSETS_DIR/arm64-v8a/"
echo ""
echo "armeabi-v7a:"
ls -lh "$ASSETS_DIR/armeabi-v7a/"

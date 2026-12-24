#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 ]]; then
  printf 'usage: %s <trusted-source-directory> <output-directory> [ghostty|validation-fixture]\n' "$0" >&2
  exit 2
fi

source_dir=$1
output_dir=$2
build_mode=${3:-ghostty}
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
build_source_dir="$output_dir/build-source"
verified_inputs="$workspace/verified-inputs.txt"

require_workspace_directory() {
  local path=$1 expected=$2
  [[ $path == "$expected" && -d $path && ! -L $path ]] || {
    printf 'unsafe directory path: %s\n' "$path" >&2
    exit 2
  }
  [[ ! -L $workspace && $(realpath -e -- "$workspace") == "$workspace" ]] || {
    printf 'unsafe workspace path\n' >&2
    exit 2
  }
  [[ $(realpath -e -- "$path") == "$expected" ]] || {
    printf 'unexpected resolved path: %s\n' "$path" >&2
    exit 2
  }
}

case $source_dir in
  "$workspace/source") ;;
  *)
    printf 'trusted source directory is outside the expected checkout location\n' >&2
    exit 2
    ;;
esac

require_workspace_directory "$output_dir" "$workspace/output"
[[ -d $source_dir && ! -L $source_dir && $(realpath -e -- "$source_dir") == "$workspace/source" ]] || {
  printf 'unsafe trusted source checkout path\n' >&2
  exit 2
}

[[ -d "$source_dir/.git" ]] || {
  printf 'trusted source checkout is not a Git repository\n' >&2
  exit 2
}
[[ -f "$source_dir/packages/ghostty/PKGBUILD" && -f "$source_dir/packages/ghostty/.SRCINFO" ]] || {
  printf 'trusted source checkout is missing required Ghostty recipe files\n' >&2
  exit 2
}

verified_commit=$(git -C "$source_dir" rev-parse HEAD)
verified_pkgbuild_sha256=$(sha256sum "$source_dir/packages/ghostty/PKGBUILD" | awk '{print $1}')
verified_srcinfo_sha256=$(sha256sum "$source_dir/packages/ghostty/.SRCINFO" | awk '{print $1}')

install -d -m 0755 -- "$output_dir"
install -d -m 0755 -- "$output_dir/build-source"
install -d -m 0750 -- "$output_dir/sources" "$output_dir/build" "$output_dir/cache" "$output_dir/tmp" "$output_dir/logs" "$output_dir/packages"
rm -rf -- "$build_source_dir"
install -d -m 0755 -- "$build_source_dir"
cp -a "$source_dir/." "$build_source_dir/"
rm -rf -- "$build_source_dir/.git"
cmp -- "$source_dir/packages/ghostty/PKGBUILD" "$build_source_dir/packages/ghostty/PKGBUILD"
cmp -- "$source_dir/packages/ghostty/.SRCINFO" "$build_source_dir/packages/ghostty/.SRCINFO"

[[ ! -e $verified_inputs && ! -L $verified_inputs ]] || {
  printf 'verified-input manifest already exists\n' >&2
  exit 2
}
install -m 0600 /dev/null "$verified_inputs"
{
  printf 'verified_packaging_commit=%s\n' "$verified_commit"
  printf 'verified_pkbuild_sha256=%s\n' "$verified_pkgbuild_sha256"
  printf 'verified_srcinfo_sha256=%s\n' "$verified_srcinfo_sha256"
} >"$verified_inputs"
chmod 0600 -- "$verified_inputs"

# Keep the exact checked-out Git tree root-owned and inaccessible to the
# builder. Only the Git-free copy below is writable during compilation.
chmod -R go-rwx -- "$source_dir"

case $build_mode in
  ghostty)
    pacman -S --needed --noconfirm \
      namcap \
      blueprint-compiler \
      pandoc-cli \
      zig \
      bzip2 \
      fontconfig \
      freetype2 \
      glibc \
      glib2 \
      gtk4 \
      gtk4-layer-shell \
      libx11 \
      harfbuzz \
      libadwaita \
      libpng \
      nautilus-python \
      oniguruma \
      pixman \
      wayland \
      zlib
    ;;
  validation-fixture)
    pacman -S --needed --noconfirm namcap
    ;;
  *)
    printf 'unsupported build mode: %s\n' "$build_mode" >&2
    exit 2
    ;;
esac

if ! id -u builder >/dev/null 2>&1; then
  useradd --create-home --shell /bin/bash builder
fi
if ! id -u validator >/dev/null 2>&1; then
  useradd --create-home --shell /bin/bash validator
fi

# The copied recipe tree and its parent stay root-owned so builder code cannot
# replace, rename, or restore recipe files around package production. makepkg
# receives only the documented writable destinations below.
chown -R root:root -- "$build_source_dir"
chmod -R go-w -- "$build_source_dir"
chown root:root -- "$output_dir"
chown -R builder:builder -- "$output_dir/sources" "$output_dir/build" "$output_dir/cache" "$output_dir/tmp" "$output_dir/logs" "$output_dir/packages"
pacman -Qqe | LC_ALL=C sort >"$output_dir/pacman-explicit-packages.txt"
pacman -Qq | LC_ALL=C sort >"$output_dir/pacman-installed-packages.txt"
{
  printf 'pacman_version='; pacman --version | sed -n '1p'
  printf 'makepkg_version='; makepkg --version | sed -n '1p'
  printf 'namcap_version='; namcap --version 2>&1 | sed -n '1p'
} >"$output_dir/toolchain-bootstrap.txt"

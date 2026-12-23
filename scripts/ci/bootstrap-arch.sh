#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'usage: %s <source-directory> <output-directory>\n' "$0" >&2
  exit 2
fi

source_dir=$1
output_dir=$2

case $source_dir in
  "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"/source) ;;
  *)
    printf 'source directory is outside the trusted checkout location\n' >&2
    exit 2
    ;;
esac

install -d -m 0755 -- "$output_dir" "$output_dir/logs" "$output_dir/packages" "$output_dir/sources" "$output_dir/validation"
pacman-key --init
pacman-key --populate archlinux
pacman -Syu --noconfirm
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

if ! id -u builder >/dev/null 2>&1; then
  useradd --create-home --shell /bin/bash builder
fi

chown -R builder:builder -- "$source_dir" "$output_dir"
pacman -Qqe | LC_ALL=C sort >"$output_dir/pacman-explicit-packages.txt"
pacman -Qq | LC_ALL=C sort >"$output_dir/pacman-installed-packages.txt"
{
  printf 'pacman_version='; pacman --version | sed -n '1p'
  printf 'makepkg_version='; makepkg --version | sed -n '1p'
  printf 'namcap_version='; namcap --version 2>&1 | sed -n '1p'
} >"$output_dir/toolchain-bootstrap.txt"

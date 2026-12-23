#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'usage: %s <source-directory> <output-directory>\n' "$0" >&2
  exit 2
fi

source_dir=$1
output_dir=$2
package_dir="$source_dir/packages/ghostty"
validation_dir="$output_dir/validation"
package_dir_out="$output_dir/packages"
mkdir -p -- "$validation_dir"

if [[ ! -f "$package_dir/PKGBUILD" || ! -f "$package_dir/.SRCINFO" ]]; then
  printf 'Ghostty package recipe files are missing\n' >&2
  exit 2
fi

mapfile -t packages < <(find "$package_dir_out" -maxdepth 1 -type f -name '*.pkg.tar.*' -print | LC_ALL=C sort)
if (( ${#packages[@]} != 4 )); then
  printf 'expected exactly four unsigned Ghostty split packages; found %s\n' "${#packages[@]}" >&2
  printf '%s\n' "${packages[@]}" >&2
  exit 1
fi

expected_names=$'ghostty\nghostty-nautilus\nghostty-shell-integration\nghostty-terminfo'
actual_names=$(pacman -Qqp "${packages[@]}" | LC_ALL=C sort)
if [[ $actual_names != "$expected_names" ]]; then
  printf 'unexpected Ghostty split-package set:\n%s\n' "$actual_names" >&2
  exit 1
fi

run_as_builder() {
  # shellcheck disable=SC2016
  runuser -u builder -- env -i \
    HOME=/home/builder \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    bash -c 'cd -- "$1" && makepkg --printsrcinfo' bash "$package_dir"
}

run_as_builder >"$validation_dir/generated.SRCINFO"
diff -u "$package_dir/.SRCINFO" "$validation_dir/generated.SRCINFO" >"$validation_dir/srcinfo-consistency.diff"

: >"$validation_dir/package-metadata.txt"
: >"$validation_dir/package-contents.txt"
: >"$validation_dir/namcap.txt"
: >"$validation_dir/namcap-classification.txt"
namcap_errors=0
for package in "${packages[@]}"; do
  printf '\n===== %s =====\n' "$(basename -- "$package")" >>"$validation_dir/package-metadata.txt"
  pacman -Qip "$package" >>"$validation_dir/package-metadata.txt"
  printf '\n===== %s =====\n' "$(basename -- "$package")" >>"$validation_dir/package-contents.txt"
  pacman -Qlp "$package" >>"$validation_dir/package-contents.txt"

  namcap_output=$(namcap "$package" 2>&1) || namcap_status=$?
  namcap_status=${namcap_status:-0}
  printf '\n===== %s (exit %s) =====\n%s\n' "$(basename -- "$package")" "$namcap_status" "$namcap_output" >>"$validation_dir/namcap.txt"
  if grep -Eq '(^|[[:space:]])E:' <<<"$namcap_output"; then
    classification=error
    namcap_errors=1
  elif grep -Eq '(^|[[:space:]])W:' <<<"$namcap_output"; then
    classification=warning
  elif (( namcap_status != 0 )); then
    classification=tool-error
    namcap_errors=1
  else
    classification=clean
  fi
  printf '%s\t%s\n' "$(basename -- "$package")" "$classification" >>"$validation_dir/namcap-classification.txt"
  unset namcap_status
done

sha256sum "${packages[@]}" | LC_ALL=C sort >"$output_dir/SHA256SUMS"
if (( namcap_errors != 0 )); then
  printf 'namcap reported error findings or failed to run\n' >&2
  exit 1
fi

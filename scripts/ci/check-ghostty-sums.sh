#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit
export LC_ALL=C
# Compare generated records, never open paths supplied by a manifest.
actual=$(
  cd "$1"
  shopt -s nullglob dotglob
  files=(*)
  [[ ${#files[@]} == 4 ]]
  for file in "${files[@]}"; do
    [[ -f $file && ! -L $file && $file == ghostty-*-x86_64.pkg.tar.zst ]]
  done
  sha256sum -- "${files[@]}" | sort
)
normalize() { sed 's|^\([0-9a-f]\{64\}  \)/__w/arch-packages/arch-packages/release-packages/|\1|'; }
normalize <"$2" | diff -u <(printf '%s\n' "$actual") -
sed '0,/^package_artifact_sha256s$/d' "$3" | normalize | diff -u <(printf '%s\n' "$actual") -
printf '%s\n' "$actual"

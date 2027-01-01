#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C.UTF-8
verify_locale() {
  local charmap
  charmap=$(locale charmap)
  printf 'Acceptance locale: %s (%s)\n' "$LC_ALL" "$charmap" >&2
  [[ $charmap == UTF-8 ]] || { printf 'UTF-8 required for Ghostty theme paths\n' >&2; exit 1; }
}
verify_locale
if [[ ${1:-} == --check-locale ]]; then
  printf '%s\n' "$LC_ALL"
  exit 0
fi
[[ ${GHOSTTY_ACCEPTANCE:-} == github-hosted && -f /.dockerenv && $EUID == 0 && $PWD == /inputs ]] || exit 2
names=(ghostty ghostty-nautilus ghostty-shell-integration ghostty-terminfo)
official=1.4.0-2
custom=1.4.1.r6.g5245f09-1
ordering=$(vercmp "$custom" "$official")
[[ $ordering == 1 ]]
pacman -Syu --noconfirm --needed diffutils >&2
# The system upgrade may replace glibc before the first package transaction.
verify_locale
# The detached signatures are already verified against the pinned signer.
# Require pacman verification too; leave repository policy untouched.
gpg --homedir /etc/pacman.d/gnupg --batch --import official/omarchy.gpg >&2
for kind in official custom; do
  policy='Required TrustAll'
  if [[ $kind == custom ]]; then policy=Optional; fi
  sed -e '/^[[:space:]]*LocalFileSigLevel[[:space:]]*=/d' \
      -e "/^\[options\]/a LocalFileSigLevel = $policy" /etc/pacman.conf >"/tmp/$kind.conf"
done

check_packages() {
  local name file actions metadata
  local -a files=()
  for name in "${names[@]}"; do
    file="$dir/$name-$version-x86_64.pkg.tar.zst"
    metadata=$(pacman --config "/tmp/$kind.conf" -Qp "$file")
    [[ $metadata == "$name $version" ]]
    files+=("$file")
  done
  printf 'Starting %s\n' "$stage"
  pacman --config "/tmp/$kind.conf" -U --noconfirm "${files[@]}"
  for name in "${names[@]}"; do
    metadata=$(pacman -Q "$name")
    [[ $metadata == "$name $version" ]]
  done
  pacman -Q "${names[@]}"
  pacman -Qkk "${names[@]}"
  pacman -Dk
  pacman -T "${names[@]/%/=$version}"
  bsdtar -xOf "${files[0]}" usr/bin/ghostty | cmp - /usr/bin/ghostty
  sha256sum /usr/bin/ghostty
  runuser -u nobody -- env HOME=/tmp ghostty +version
  actions=$(runuser -u nobody -- env HOME=/tmp ghostty +list-actions)
  [[ -n $actions ]]
  if grep -Fxq copy_last_command_output <<<"$actions"; then present=yes; fi
  [[ $kind:$present == custom:yes || $kind:$present == official:no ]]
}
transition() {
  local stage=$1 kind=$2 version=$3 dir=$4 present=no
  # Reserve stdout for the checked result. All package output goes to the log.
  check_packages >&2
  printf '%s\t%s\t%s\t%s\n' "$stage" "$kind" "$version" "$present"
}
printf 'stage\torigin\tversion\tcopy_last_command_output\n'
transition install official "$official" official
transition upgrade custom "$custom" unsigned-packages
transition downgrade official "$official" official
transition restore custom "$custom" unsigned-packages

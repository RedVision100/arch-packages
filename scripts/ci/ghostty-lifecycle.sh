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
mount_options=$(findmnt -n -o OPTIONS -T /inputs)
[[ ,$mount_options, == *,ro,* ]]
names=(ghostty ghostty-nautilus ghostty-shell-integration ghostty-terminfo)
official=1.4.0-2
custom=1.4.1.r6.g5245f09-1
ordering=$(vercmp "$custom" "$official")
[[ $ordering == 1 ]]
configs=$(mktemp -d)
for kind in official custom; do
  bash /config.sh /etc/pacman.conf "$kind" >"$configs/$kind.conf"
done
pacman --config "$configs/official.conf" -Syu --noconfirm --needed diffutils >&2
# The system upgrade may replace glibc before the first package transaction.
verify_locale
# The detached signatures are already verified against the pinned signer.
# Require pacman verification too; leave repository policy untouched.
gpg --homedir /etc/pacman.d/gnupg --batch --import official/omarchy.gpg >&2

preflight() {
  local kind dir conf version name file policy exclusions
  local -a files
  [[ $(uname -m) == x86_64 && -x /lib64/ld-linux-x86-64.so.2 ]]

  [[ -w /usr/share && -w /usr/bin && -w /var/lib/pacman && ! -e /var/lib/pacman/db.lck ]]
  runuser -u nobody -- test -w /tmp
  df -h /usr /var /tmp
  pacman --config "$configs/official.conf" -Dk
  for kind in official custom; do
    conf="$configs/$kind.conf"
    # Recheck the effective policy with the upgraded pacman parser.
    pacman-conf -c "$conf" | diff -u "$conf" -
    exclusions=$(pacman-conf -c "$conf" NoExtract NoUpgrade)
    [[ -z $exclusions ]]
    policy=$(pacman-conf -c "$conf" LocalFileSigLevel)
    if [[ $kind == official ]]; then
      [[ $policy == $'PackageRequired\nPackageTrustAll' ]]
      dir=official; version=$official
    else
      [[ $policy == $'PackageOptional\nPackageTrustedOnly' ]]
      dir=unsigned-packages; version=$custom
    fi
    printf 'Preflight %s: no extraction exclusions; effective policy:\n' "$kind"
    pacman-conf -c "$conf" -v SigLevel LocalFileSigLevel
    files=()
    for name in "${names[@]}"; do
      file="$dir/$name-$version-x86_64.pkg.tar.zst"
      [[ -r $file ]]
      bsdtar -tf "$file" >/dev/null
      files+=("$file")
    done
    # Ask libalpm to resolve both complete sets without installing either.
    pacman --config "$conf" -Up --noconfirm --print-format '%n %v' "${files[@]}"
  done
  printf 'Environment preflight passed\n'
}
preflight >&2

check_payload() {
  local archive=$1 path

  for path in usr/share/man/man1/ghostty.1.gz usr/share/man/man5/ghostty.5.gz \
    'usr/share/ghostty/themes/Condo — Couple on Blue Striped Chair' \
    'usr/share/ghostty/themes/Łowicz Kodra (Light)'; do
    if [[ $kind == custom ]]; then
      [[ -f /$path && -s /$path && ! -L /$path ]]
      bsdtar -xOf "$archive" "$path" | cmp - "/$path"
      printf 'Verified /%s\n' "$path"
    else
      [[ ! -e /$path && ! -L /$path ]]
    fi
  done
}

check_packages() {
  local name file actions metadata
  local -a files=()
  for name in "${names[@]}"; do
    file="$dir/$name-$version-x86_64.pkg.tar.zst"
    metadata=$(pacman --config "$configs/$kind.conf" -Qp "$file")
    [[ $metadata == "$name $version" ]]
    files+=("$file")
  done
  printf 'Starting %s\n' "$stage"
  pacman --config "$configs/$kind.conf" -U --noconfirm "${files[@]}"
  for name in "${names[@]}"; do
    metadata=$(pacman --config "$configs/$kind.conf" -Q "$name")
    [[ $metadata == "$name $version" ]]
  done
  pacman --config "$configs/$kind.conf" -Q "${names[@]}"
  pacman --config "$configs/$kind.conf" -Qkk "${names[@]}" | tee "$configs/$stage.integrity"
  for name in "${names[@]}"; do
    grep -Eq "^$name: [1-9][0-9]* total files, 0 altered files$" "$configs/$stage.integrity"
  done
  pacman --config "$configs/$kind.conf" -Dk
  pacman --config "$configs/$kind.conf" -T "${names[@]/%/=$version}"
  check_payload "${files[0]}"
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

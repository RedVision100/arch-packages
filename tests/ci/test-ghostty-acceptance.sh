#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
# Reproduce the first missing theme from build 7 and verify the following entry.
lifecycle=scripts/ci/ghostty-lifecycle.sh
theme='Condo — Couple on Blue Striped Chair'
mkdir "$work/source" "$work/extracted"
printf 'theme\n' >"$work/source/$theme"
printf 'after\n' >"$work/source/after"
LC_ALL=C.UTF-8 bsdtar --format pax -cf "$work/themes.tar" -C "$work/source" "$theme" after
archive_locale=$(LC_ALL=C bash "$lifecycle" --check-locale)
[[ $archive_locale == C.UTF-8 ]]
LC_ALL="$archive_locale" bsdtar -xf "$work/themes.tar" -C "$work/extracted"
for file in "$theme" after; do
  cmp "$work/source/$file" "$work/extracted/$file"
done
# Override locale only in the probe process, never in the parent test shell.
printf '%s\n' 'locale() { echo ANSI_X3.4-1968; }' >"$work/no-utf8.bash"
if BASH_ENV="$work/no-utf8.bash" bash "$lifecycle" --check-locale; then
  printf 'non-UTF-8 locale was accepted\n' >&2
  exit 1
fi

mkdir "$work/packages"
for name in ghostty ghostty-{nautilus,shell-integration,terminfo}; do
  echo "$name" >"$work/packages/$name-1-1-x86_64.pkg.tar.zst"
done
(cd "$work/packages" && sha256sum -- *) | LC_ALL=C sort >"$work/sums"
printf 'package_artifact_sha256s\n' >"$work/provenance"
cat "$work/sums" >>"$work/provenance"
verify() { bash scripts/ci/check-ghostty-sums.sh "$work/packages" "$work/sums" "$work/provenance"; }
verify
sed -i 's|  ghostty|  /__w/arch-packages/arch-packages/release-packages/ghostty|' "$work/sums" "$work/provenance"
verify
cp "$work/provenance" "$work/original"
echo extra >>"$work/provenance"
if verify; then exit 1; fi
cp "$work/original" "$work/provenance"
echo changed >>"$work/packages/ghostty-1-1-x86_64.pkg.tar.zst"
if verify; then exit 1; fi

check() { bash scripts/ci/check-ghostty-stages.sh "$work/stages.tsv"; }
printf 'stage\torigin\tversion\tcopy_last_command_output\n' >"$work/stages.tsv"
printf 'install\tofficial\t1.4.0-2\tno\nupgrade\tcustom\t1.4.1.r6.g5245f09-1\tyes\n' >>"$work/stages.tsv"
if check; then exit 1; fi
printf 'downgrade\tofficial\t1.4.0-2\tno\nrestore\tcustom\t1.4.1.r6.g5245f09-1\tyes\n' >>"$work/stages.tsv"
check
cp "$work/stages.tsv" "$work/good"
for mutation in '2d' '3p' '4s/no/yes/' '5s/custom/official/' '3s/1.4/1.5/' '2h;2d;3G'; do
  sed "$mutation" "$work/good" >"$work/stages.tsv"
  if check; then exit 1; fi
done

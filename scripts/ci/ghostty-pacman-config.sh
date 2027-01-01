#!/usr/bin/env bash
# Print a transaction config only. Never write to /etc or invoke pacman here.
set -euo pipefail
case $2 in
  official) policy='Required TrustAll' ;;
  custom) policy='Optional' ;;
  *) exit 2 ;;
esac

# Expand all Includes first. Fail on parser warnings as well as fatal errors.
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
resolve() {
  pacman-conf --config "$1" 2>"$work/errors" || { cat "$work/errors" >&2; exit 1; }
  if [[ -s $work/errors ]]; then cat "$work/errors" >&2; exit 1; fi
}
resolve "$1" >"$work/image"
# The pinned image uses inherited package signatures and optional signed DBs.
# Reject unexpected repo overrides rather than accidentally relaxing policy.
levels=$(grep '^SigLevel = ' "$work/image")
[[ $levels == $'SigLevel = PackageRequired\nSigLevel = PackageTrustedOnly\nSigLevel = DatabaseOptional\nSigLevel = DatabaseTrustedOnly' ]] || {
  printf 'Unexpected repository signature policy\n' >&2
  exit 1
}
repos=$(pacman-conf -c "$work/image" --repo-list)
[[ $repos == $'core\nextra' ]]
for repo in core extra; do
  servers=$(pacman-conf -c "$work/image" --repo "$repo" Server)
  [[ -n $servers ]]
  while IFS= read -r server; do [[ $server == https://* ]]; done <<<"$servers"
done

# Explicit DBPath and GPGDir lose their default trailing slash on reparse.
sed -E '/^(NoExtract|NoUpgrade|LocalFileSigLevel) = /d; /^(DBPath|GPGDir) = /s:/$::' "$work/image" >"$work/base"
sed "/^\[options\]/a LocalFileSigLevel = $policy" "$work/base" >"$work/config"
resolve "$work/config" >"$work/resolved"
# Nothing else, including mirror order or repository trust, may change.
sed '/^LocalFileSigLevel = /d' "$work/resolved" | diff -u "$work/base" -
cat "$work/resolved"

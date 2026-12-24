#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
validation_script="$repo_root/scripts/ci/validate-ghostty-artifacts.sh"

# The validation recipe is protected/read-only. makepkg --printsrcinfo still
# initializes its configured BUILDDIR, so the validator must be given separate
# writable makepkg destinations rather than write access to the recipe tree.
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/ci-validator-dirs.XXXXXX")
trap 'chmod -R u+w -- "$work_dir"; rm -rf -- "$work_dir"' EXIT
recipe_dir="$work_dir/recipe"
validator_work="$work_dir/validator-work"
mkdir -p -- "$recipe_dir" "$validator_work"/{build,sources,packages,logs,cache,tmp}
printf 'pkgname=fixture\npkgver=1\npkgrel=1\narch=(any)\n' >"$recipe_dir/PKGBUILD"
chmod 0555 -- "$recipe_dir"
chmod 0444 -- "$recipe_dir/PKGBUILD"

if (cd "$recipe_dir" && HOME="$validator_work/home" BUILDDIR="$validator_work/build" SRCDEST="$validator_work/sources" PKGDEST="$validator_work/packages" LOGDEST="$validator_work/logs" XDG_CACHE_HOME="$validator_work/cache" TMPDIR="$validator_work/tmp" makepkg --printsrcinfo >"$validator_work/generated.SRCINFO"); then
  grep -Fxq 'pkgname = fixture' "$validator_work/generated.SRCINFO"
else
  printf 'makepkg --printsrcinfo did not accept dedicated validator directories\n' >&2
  exit 1
fi

# The real validator path must configure every makepkg working location under a
# validator-owned tree and execute the command as validator, never builder.
grep -Fq 'validator_work_dir="$workspace/validator-work"' "$validation_script"
grep -Fq 'BUILDDIR="$validator_work_dir/build"' "$validation_script"
grep -Fq 'SRCDEST="$validator_work_dir/sources"' "$validation_script"
grep -Fq 'PKGDEST="$validator_work_dir/packages"' "$validation_script"
grep -Fq 'LOGDEST="$validator_work_dir/logs"' "$validation_script"
grep -Fq 'XDG_CACHE_HOME="$validator_work_dir/cache"' "$validation_script"
grep -Fq 'TMPDIR="$validator_work_dir/tmp"' "$validation_script"
grep -Fq "run_as_validator bash -c 'cd -- \"\$1\" && makepkg --printsrcinfo'" "$validation_script"
if grep -Fq 'run_as_builder' "$validation_script"; then
  printf 'validation still invokes makepkg as builder\n' >&2
  exit 1
fi

printf 'validator directory configuration tests passed\n'

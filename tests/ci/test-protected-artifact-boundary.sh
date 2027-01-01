#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
stage_script="$repo_root/scripts/ci/stage-ghostty-artifacts.sh"
diagnostics_script="$repo_root/scripts/ci/collect-diagnostics.sh"
provenance_script="$repo_root/scripts/ci/write-provenance.sh"
bootstrap_script="$repo_root/scripts/ci/bootstrap-arch.sh"
validation_script="$repo_root/scripts/ci/validate-ghostty-artifacts.sh"
initializer_script="$repo_root/scripts/ci/initialize-diagnostics.sh"

# Protected staging is a privileged workflow phase. It must not accept a
# builder-provided output path or quietly run as the non-root builder.
grep -Fq 'require_workspace_directory "$output_dir" "$workspace/output"' "$stage_script"
grep -Fq 'protected artifact staging must run as root' "$stage_script"
grep -Fq 'ensure_builder_is_stopped' "$stage_script"
grep -Fq 'builder process survived termination' "$stage_script"
grep -Fq 'cp --reflink=auto --no-dereference --preserve=mode,timestamps -- "$entry"' "$stage_script"
grep -Fq 'validate_release_manifest' "$stage_script"
grep -Fq 'output_available=false' "$diagnostics_script"
grep -Fq 'copy_regular_evidence' "$diagnostics_script"
grep -Fq 'max_count=32' "$diagnostics_script"
grep -Fq 'max_size=$((64 * 1024 * 1024))' "$diagnostics_script"

# Recipes remain root-owned and read-only; only supported makepkg working
# directories are builder-writable. Archive parsing runs as a distinct
# validator which cannot modify the protected release or provenance trees.
grep -Fq 'chown -R root:root -- "$build_source_dir"' "$bootstrap_script"
grep -Fq 'chmod -R go-w -- "$build_source_dir"' "$bootstrap_script"
grep -Fq '"$output_dir/sources" "$output_dir/build" "$output_dir/cache" "$output_dir/tmp" "$output_dir/logs" "$output_dir/packages"' "$bootstrap_script"
grep -Fq 'useradd --create-home --shell /bin/bash validator' "$bootstrap_script"
grep -Fq 'XDG_CACHE_HOME="$output_dir/cache"' "$repo_root/scripts/ci/run-package-build.sh"
grep -Fq 'TMPDIR="$output_dir/tmp"' "$repo_root/scripts/ci/run-package-build.sh"
grep -Fq 'runuser -u validator -- env -i' "$validation_script"
grep -Fq 'validator-reports' "$validation_script"
grep -Fq 'ensure_validator_is_stopped' "$validation_script"
grep -Fq 'initialize-diagnostics.sh' "$repo_root/.github/workflows/reusable-arch-package-build.yml"

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/ci-artifact-boundary.XXXXXX")
trap 'rm -rf -- "$work_dir"' EXIT
workspace="$work_dir/workspace"
output_dir="$workspace/output"
release_dir="$workspace/release-packages"
diagnostics_dir="$workspace/diagnostics"
mkdir -p -- "$output_dir/packages" "$output_dir/logs" "$output_dir/validation"
GITHUB_WORKSPACE="$workspace" unshare -Ur -- bash "$initializer_script"
grep -Fxq 'diagnostic_state=initialized' "$diagnostics_dir/early-status.txt"

for name in ghostty ghostty-nautilus ghostty-shell-integration ghostty-terminfo; do
  printf '%s\n' "$name" >"$output_dir/packages/$name-1.0-1-x86_64.pkg.tar.zst"
done
printf 'build log\n' >"$output_dir/logs/makepkg.log"
printf 'source log\n' >"$output_dir/logs/verifysource.log"
printf 'provenance\n' >"$output_dir/provenance.txt"
printf 'status\n' >"$output_dir/provenance-status.txt"
printf 'resource\n' >"$output_dir/resources-initial.txt"

# An output alias is not an approved privileged-operation target.
ln -s output "$workspace/not-output"
if GITHUB_WORKSPACE="$workspace" unshare -Ur -- bash "$stage_script" "$workspace/not-output" "$release_dir"; then
  printf 'unsafe output alias was accepted\n' >&2
  exit 1
fi
rm -- "$workspace/not-output"

GITHUB_WORKSPACE="$workspace" unshare -Ur -- bash "$stage_script" "$output_dir" "$release_dir"
[[ -d $release_dir && ! -L $release_dir ]]
[[ $(find "$release_dir" -maxdepth 1 -type f -name '*.pkg.tar.*' | wc -l) -eq 4 ]]

# A builder-controlled replacement after staging cannot alter protected files.
printf 'tampered\n' >"$output_dir/packages/ghostty-1.0-1-x86_64.pkg.tar.zst"
if cmp -s "$output_dir/packages/ghostty-1.0-1-x86_64.pkg.tar.zst" "$release_dir/ghostty-1.0-1-x86_64.pkg.tar.zst"; then
  printf 'protected candidate changed after builder replacement\n' >&2
  exit 1
fi

# Provenance hashes the protected upload candidates and rejects a replacement
# after checksum generation.
source_dir="$workspace/source"
mkdir -p -- "$source_dir/packages/ghostty"
printf 'pkgbase=ghostty\n' >"$source_dir/packages/ghostty/PKGBUILD"
printf 'pkgbase = ghostty\n' >"$source_dir/packages/ghostty/.SRCINFO"
git -C "$source_dir" init -q
git -C "$source_dir" add packages
git -C "$source_dir" -c user.name=test -c user.email=test@example.invalid commit -qm test
commit=$(git -C "$source_dir" rev-parse HEAD)
printf 'verified_packaging_commit=%s\n' "$commit" >"$workspace/verified-inputs.txt"
(cd "$release_dir" && sha256sum -- *.pkg.tar.*) | LC_ALL=C sort >"$release_dir/SHA256SUMS"
github_output="$workspace/github-output"
GITHUB_WORKSPACE="$workspace" GITHUB_REPOSITORY=RedVision100/arch-packages GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main GITHUB_WORKFLOW_SHA="$commit" REQUESTED_PACKAGING_COMMIT="$commit" PACKAGE_JOBS=1 RUNNER_OS=Linux RUNNER_ARCH=X64 GITHUB_OUTPUT="$github_output" unshare -Ur -- bash "$provenance_script" "$source_dir" "$output_dir" sha256:index sha256:amd64
grep -Fxq 'complete=true' "$github_output"
rm -rf -- "$workspace/provenance"
printf 'replacement\n' >>"$release_dir/ghostty-1.0-1-x86_64.pkg.tar.zst"
if GITHUB_WORKSPACE="$workspace" GITHUB_REPOSITORY=RedVision100/arch-packages GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main GITHUB_WORKFLOW_SHA="$commit" REQUESTED_PACKAGING_COMMIT="$commit" PACKAGE_JOBS=1 RUNNER_OS=Linux RUNNER_ARCH=X64 GITHUB_OUTPUT="$github_output" unshare -Ur -- bash "$provenance_script" "$source_dir" "$output_dir" sha256:index sha256:amd64; then
  printf 'provenance accepted a protected-artifact replacement\n' >&2
  exit 1
fi

# Symlinked package candidates are rejected before privileged collection.
rm -rf -- "$release_dir"
rm -- "$output_dir/packages/ghostty-1.0-1-x86_64.pkg.tar.zst"
ln -s /etc/passwd "$output_dir/packages/ghostty-1.0-1-x86_64.pkg.tar.zst"
if GITHUB_WORKSPACE="$workspace" unshare -Ur -- bash "$stage_script" "$output_dir" "$release_dir"; then
  printf 'symlink candidate was accepted\n' >&2
  exit 1
fi
rm -- "$output_dir/packages/ghostty-1.0-1-x86_64.pkg.tar.zst"

# Diagnostics copy only regular allowlisted evidence; unexpected cache content
# and symlinks never enter the protected diagnostics directory.
mkdir -p -- "$output_dir/build" "$output_dir/sources"
printf 'cache\n' >"$output_dir/build/secret"
ln -s /etc/passwd "$output_dir/logs/unsafe-link"
GITHUB_WORKSPACE="$workspace" unshare -Ur -- bash "$diagnostics_script" "$output_dir" "$release_dir" "$diagnostics_dir"
[[ -f $diagnostics_dir/logs/makepkg.log ]]
[[ ! -e $diagnostics_dir/logs/unsafe-link ]]
[[ ! -e $diagnostics_dir/build/secret ]]

printf 'protected artifact boundary tests passed\n'

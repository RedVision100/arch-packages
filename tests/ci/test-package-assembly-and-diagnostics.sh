#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
workflow="$repo_root/.github/workflows/reusable-arch-package-build.yml"
pkgbuild="$repo_root/packages/ghostty/PKGBUILD"
bootstrap="$repo_root/scripts/ci/bootstrap-arch.sh"
build="$repo_root/scripts/ci/run-package-build.sh"
provenance="$repo_root/scripts/ci/write-provenance.sh"
diagnostics="$repo_root/scripts/ci/collect-diagnostics.sh"

# Application builds do not emit libghostty-vt headers/libraries. Their removal
# is optional; split-package payloads remain required and must not be weakened.
grep -Fq 'rm -rf -- "$pkgdir/usr/include" "$pkgdir/usr/lib"/libghostty-vt.*' "$pkgbuild"
if grep -Fq 'rm -r "$pkgdir/usr/include" "$pkgdir/usr/lib/libghostty-vt."*' "$pkgbuild"; then
  exit 1
fi
grep -Fq 'rm -r "$pkgdir/usr/share/terminfo"' "$pkgbuild"
grep -Fq 'rm -r "$pkgdir/usr/share/ghostty/shell-integration"' "$pkgbuild"
grep -Fq 'rm -r "$pkgdir/usr/share/nautilus-python/"' "$pkgbuild"

# The checked-out Git repository stays trusted; only a Git-free copy becomes
# builder-writable. Input hashes are captured before the transfer.
grep -Fq 'build_source_dir="$output_dir/build-source"' "$bootstrap"
grep -Fq 'verified_inputs="$workspace/verified-inputs.txt"' "$bootstrap"
grep -Fq 'git -C "$source_dir" rev-parse HEAD' "$bootstrap"
grep -Fq 'cp -a "$source_dir/." "$build_source_dir/"' "$bootstrap"
grep -Fq 'rm -rf -- "$build_source_dir/.git"' "$bootstrap"
grep -Fq 'cmp -- "$source_dir/packages/ghostty/PKGBUILD" "$build_source_dir/packages/ghostty/PKGBUILD"' "$bootstrap"
grep -Fq 'chmod -R go-rwx -- "$source_dir"' "$bootstrap"
grep -Fq 'chown -R root:root -- "$build_source_dir"' "$bootstrap"
grep -Fq 'chmod -R go-w -- "$build_source_dir"' "$bootstrap"
grep -Fq 'chown -R builder:builder -- "$output_dir/sources" "$output_dir/build" "$output_dir/cache" "$output_dir/tmp" "$output_dir/logs" "$output_dir/packages"' "$bootstrap"
if grep -Fq 'chown -R builder:builder -- "$source_dir"' "$bootstrap"; then
  exit 1
fi
grep -Fq '"${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"/output/build-source' "$build"
if grep -Fq 'safe.directory' "$provenance"; then
  exit 1
fi
grep -Fq 'verified-inputs.txt' "$provenance"
grep -Fq 'release-packages' "$provenance"
grep -Fq 'stage-ghostty-artifacts.sh' "$workflow"
grep -Fq 'collect-diagnostics.sh' "$workflow"

# Diagnostics must be a bounded evidence set, never the complete output tree.
grep -Fq 'path: ${{ github.workspace }}/diagnostics' "$workflow"
grep -Fq 'path: ${{ github.workspace }}/release-packages/*.pkg.tar.*' "$workflow"
grep -Fq 'logs/makepkg.log logs/verifysource.log' "$diagnostics"
grep -Fq 'max_count=32' "$diagnostics"
grep -Fq 'max_size=$((64 * 1024 * 1024))' "$diagnostics"
if grep -Fq '${{ env.OUTPUT_DIR }}' "$workflow" | grep -Fq 'path:'; then
  exit 1
fi

# A root-held verified-input manifest is sufficient for complete provenance;
# the builder worktree itself does not need Git metadata.
workspace=$(mktemp -d "${TMPDIR:-/tmp}/ci-provenance.XXXXXX")
trap 'rm -rf -- "$workspace"' EXIT
source_dir="$workspace/source"
output_dir="$workspace/output"
github_output="$workspace/github-output"
mkdir -p -- "$source_dir/packages/ghostty" "$output_dir"
printf 'pkgbase=ghostty\n' >"$source_dir/packages/ghostty/PKGBUILD"
printf 'pkgbase = ghostty\n' >"$source_dir/packages/ghostty/.SRCINFO"
git -C "$source_dir" init -q
git -C "$source_dir" add packages
git -C "$source_dir" -c user.name=test -c user.email=test@example.invalid commit -qm test
commit=$(git -C "$source_dir" rev-parse HEAD)
pkgbuild_hash=$(sha256sum "$source_dir/packages/ghostty/PKGBUILD" | awk '{print $1}')
srcinfo_hash=$(sha256sum "$source_dir/packages/ghostty/.SRCINFO" | awk '{print $1}')
printf 'verified_packaging_commit=%s\nverified_pkbuild_sha256=%s\nverified_srcinfo_sha256=%s\n' "$commit" "$pkgbuild_hash" "$srcinfo_hash" >"$workspace/verified-inputs.txt"

GITHUB_WORKSPACE="$workspace" \
GITHUB_REPOSITORY=RedVision100/arch-packages \
GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main \
GITHUB_WORKFLOW_SHA=0000000000000000000000000000000000000000 \
REQUESTED_PACKAGING_COMMIT="$commit" \
PACKAGE_JOBS=1 \
RUNNER_OS=Linux \
RUNNER_ARCH=X64 \
GITHUB_OUTPUT="$github_output" \
unshare -Ur -- bash "$provenance" "$source_dir" "$output_dir" sha256:index sha256:amd64

grep -Fxq 'provenance_state=complete' "$workspace/provenance/provenance.txt"
grep -Fxq "checked_out_packaging_commit=$commit" "$workspace/provenance/provenance.txt"
grep -Fxq "verified_packaging_commit=$commit" "$workspace/provenance/provenance.txt"
grep -Fxq 'complete=true' "$github_output"

printf 'package assembly, ownership, and diagnostic-scope tests passed\n'

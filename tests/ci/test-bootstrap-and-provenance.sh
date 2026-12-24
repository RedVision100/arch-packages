#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
workflow="$repo_root/.github/workflows/reusable-arch-package-build.yml"
provenance_script="$repo_root/scripts/ci/write-provenance.sh"

bootstrap_line=$(grep -nF 'name: Bootstrap Git prerequisites' "$workflow" | cut -d: -f1)
checkout_line=$(grep -nF 'name: Check out trusted workflow scripts' "$workflow" | cut -d: -f1)
[[ -n $bootstrap_line && -n $checkout_line && $bootstrap_line -lt $checkout_line ]]
grep -Fq 'pacman -Syu --noconfirm git' "$workflow"
grep -Fq 'command -v git' "$workflow"
grep -Fq 'id: provenance' "$workflow"
grep -Fq "steps.provenance.outputs.complete == 'true'" "$workflow"

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/ci-bootstrap-provenance.XXXXXX")
trap 'rm -rf -- "$work_dir"' EXIT
source_dir="$work_dir/source"
output_dir="$work_dir/output"
github_output="$work_dir/github-output"
mkdir -p -- "$source_dir/packages/ghostty" "$output_dir"
: >"$source_dir/packages/ghostty/PKGBUILD"
: >"$source_dir/packages/ghostty/.SRCINFO"

GITHUB_WORKSPACE="$work_dir" \
GITHUB_REPOSITORY=RedVision100/arch-packages \
GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main \
GITHUB_WORKFLOW_SHA=0000000000000000000000000000000000000000 \
REQUESTED_PACKAGING_COMMIT=0000000000000000000000000000000000000000 \
PACKAGE_JOBS=1 \
RUNNER_OS=Linux \
RUNNER_ARCH=X64 \
GITHUB_OUTPUT="$github_output" \
unshare -Ur -- bash "$provenance_script" "$source_dir" "$output_dir" sha256:index sha256:amd64

grep -Fxq 'provenance_state=incomplete' "$work_dir/provenance/provenance.txt"
grep -Fxq 'missing_input=source/.git' "$work_dir/provenance/provenance-status.txt"
grep -Fxq 'complete=false' "$github_output"

# Even when checkout/output initialization never occurred, provenance records an
# explicit incomplete state and early diagnostics can remain uploadable.
early_workspace="$work_dir/early"
early_output="$early_workspace/github-output"
mkdir -p -- "$early_workspace"
GITHUB_WORKSPACE="$early_workspace" \
GITHUB_OUTPUT="$early_output" \
unshare -Ur -- bash "$provenance_script" "$early_workspace/source" "$early_workspace/output" sha256:index sha256:amd64
grep -Fxq 'missing_input=source' "$early_workspace/provenance/provenance.txt"
grep -Fxq 'missing_input=output' "$early_workspace/provenance/provenance.txt"
grep -Fxq 'complete=false' "$early_output"

# If protected candidates were staged but validation did not produce their
# checksums, provenance must be explicit incomplete evidence rather than a
# secondary failure. The upload gate then remains closed via complete=false.
checksum_workspace="$work_dir/missing-checksums"
checksum_source="$checksum_workspace/source"
checksum_output="$checksum_workspace/output"
checksum_release="$checksum_workspace/release-packages"
checksum_github_output="$checksum_workspace/github-output"
mkdir -p -- "$checksum_source/packages/ghostty" "$checksum_output" "$checksum_release"
printf 'pkgbase=ghostty\n' >"$checksum_source/packages/ghostty/PKGBUILD"
printf 'pkgbase = ghostty\n' >"$checksum_source/packages/ghostty/.SRCINFO"
git -C "$checksum_source" init -q
git -C "$checksum_source" add packages
git -C "$checksum_source" -c user.name=test -c user.email=test@example.invalid commit -qm test
checksum_commit=$(git -C "$checksum_source" rev-parse HEAD)
printf 'verified_packaging_commit=%s\n' "$checksum_commit" >"$checksum_workspace/verified-inputs.txt"
: >"$checksum_release/ghostty-1-1-x86_64.pkg.tar.zst"
GITHUB_WORKSPACE="$checksum_workspace" \
GITHUB_REPOSITORY=RedVision100/arch-packages \
GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main \
GITHUB_WORKFLOW_SHA="$checksum_commit" \
REQUESTED_PACKAGING_COMMIT="$checksum_commit" \
PACKAGE_JOBS=1 \
RUNNER_OS=Linux \
RUNNER_ARCH=X64 \
GITHUB_OUTPUT="$checksum_github_output" \
unshare -Ur -- bash "$provenance_script" "$checksum_source" "$checksum_output" sha256:index sha256:amd64
grep -Fxq 'provenance_state=incomplete' "$checksum_workspace/provenance/provenance.txt"
grep -Fxq 'missing_input=release-packages/SHA256SUMS' "$checksum_workspace/provenance/provenance.txt"
grep -Fxq 'complete=false' "$checksum_github_output"

printf 'bootstrap and incomplete-provenance tests passed\n'

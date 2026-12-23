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
mkdir -p -- "$source_dir/packages/ghostty"
: >"$source_dir/packages/ghostty/PKGBUILD"
: >"$source_dir/packages/ghostty/.SRCINFO"

GITHUB_REPOSITORY=RedVision100/arch-packages \
GITHUB_WORKFLOW_REF=RedVision100/arch-packages/.github/workflows/reusable-arch-package-build.yml@refs/heads/main \
GITHUB_WORKFLOW_SHA=0000000000000000000000000000000000000000 \
REQUESTED_PACKAGING_COMMIT=0000000000000000000000000000000000000000 \
PACKAGE_JOBS=1 \
RUNNER_OS=Linux \
RUNNER_ARCH=X64 \
GITHUB_OUTPUT="$github_output" \
bash "$provenance_script" "$source_dir" "$output_dir" sha256:index sha256:amd64

grep -Fxq 'provenance_state=incomplete' "$output_dir/provenance.txt"
grep -Fxq 'missing_input=source/.git' "$output_dir/provenance-status.txt"
grep -Fxq 'complete=false' "$github_output"

printf 'bootstrap and incomplete-provenance tests passed\n'

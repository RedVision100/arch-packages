#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
workflow="$repo_root/.github/workflows/ghostty-validation-preflight.yml"
bootstrap="$repo_root/scripts/ci/bootstrap-arch.sh"
fixture_builder="$repo_root/scripts/ci/build-validation-fixtures.sh"
provenance="$repo_root/scripts/ci/write-provenance.sh"

# The preflight is deliberately manual, read-only, and diagnostic-only. It may
# exercise production scripts with synthetic candidates but must never expose a
# package-upload or release path.
grep -Fq 'workflow_dispatch:' "$workflow"
grep -Fq 'contents: read' "$workflow"
grep -Fq 'image: docker.io/library/archlinux@sha256:754e5935939a70ad97ee24578ecab61bd0d04575d9d6ad0a4063bda57c825d36' "$workflow"
grep -Fq 'bootstrap-arch.sh' "$workflow"
grep -Fq 'validation-fixture' "$workflow"
grep -Fq 'stage-ghostty-artifacts.sh' "$workflow"
grep -Fq 'validate-ghostty-artifacts.sh' "$workflow"
grep -Fq 'write-provenance.sh' "$workflow"
grep -Fq 'collect-diagnostics.sh' "$workflow"
grep -Fq 'name: Initialize guarded preflight output directory' "$workflow"
grep -Fq "test ! -e \"\$OUTPUT_DIR\"" "$workflow"
grep -Fq "test ! -L \"\$OUTPUT_DIR\"" "$workflow"
grep -Fq "install -d -m 0755 -- \"\$OUTPUT_DIR\"" "$workflow"
initialize_line=$(grep -nF 'name: Initialize guarded preflight output directory' "$workflow" | cut -d: -f1)
bootstrap_line=$(grep -nF 'name: Bootstrap validation-fixture container' "$workflow" | cut -d: -f1)
[[ -n $initialize_line && -n $bootstrap_line && $initialize_line -lt $bootstrap_line ]]
grep -Fq 'synthetic_fixture=true' "$workflow"
grep -Fq 'logical_production_upload_gate=true' "$workflow"
grep -Fq 'production_release_authorized=false' "$workflow"
grep -Fq 'diagnostics' "$workflow"
if grep -Fq 'Upload unsigned packages' "$workflow" || grep -Fq 'release-packages/*.pkg.tar.*' "$workflow"; then
  printf 'preflight must not upload synthetic package archives\n' >&2
  exit 1
fi

# Bootstrap keeps trusted recipe ownership boundaries while avoiding the
# Ghostty compiler/dependency set in fixture mode.
grep -Fq 'validation-fixture' "$bootstrap"
grep -Fq 'namcap' "$bootstrap"
if grep -Fq 'zig' "$fixture_builder"; then
  printf 'fixture builder must not invoke Zig\n' >&2
  exit 1
fi
grep -Fq 'ghostty-shell-integration' "$fixture_builder"
grep -Fq 'ghostty-terminfo' "$fixture_builder"
grep -Fq 'ghostty-nautilus' "$fixture_builder"
grep -Fq "SYNTHETIC_FIXTURE: 'true'" "$workflow"
grep -Fq 'synthetic_fixture=true' "$provenance"

printf 'validation preflight isolation tests passed\n'

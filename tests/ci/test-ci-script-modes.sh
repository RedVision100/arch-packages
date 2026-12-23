#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
workflow="$repo_root/.github/workflows/reusable-arch-package-build.yml"

mapfile -t invoked < <(
  grep -oE 'ci-trusted/scripts/ci/[a-z-]+\.sh' "$workflow" |
    sed 's#ci-trusted/##' |
    sort -u
)

expected=(
  scripts/ci/bootstrap-arch.sh
  scripts/ci/monitor-resources.sh
  scripts/ci/probe-resources.sh
  scripts/ci/run-package-build.sh
  scripts/ci/validate-ghostty-artifacts.sh
  scripts/ci/validate-inputs.sh
  scripts/ci/write-provenance.sh
)

if [[ ${invoked[*]} != "${expected[*]}" ]]; then
  printf 'workflow direct-invocation inventory changed unexpectedly\n' >&2
  printf 'expected: %s\nactual:   %s\n' "${expected[*]}" "${invoked[*]}" >&2
  exit 1
fi

for path in "${invoked[@]}"; do
  mode=$(git -C "$repo_root" ls-files --stage -- "$path" | awk '{print $1}')
  if [[ $mode != 100755 ]]; then
    printf '%s must be Git mode 100755; found %s\n' "$path" "${mode:-untracked}" >&2
    exit 1
  fi
done

printf 'CI direct-script mode tests passed\n'

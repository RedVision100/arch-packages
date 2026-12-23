#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck disable=SC1091
source "$script_dir/../../scripts/ci/validate-inputs.sh"

valid_commit='b723287063a6587486566174fa93c51faf3c16e8'

assert_accepts() {
  if ! validate_inputs "$@" >/dev/null 2>&1; then
    printf 'expected validation to accept: %q\n' "$*" >&2
    return 1
  fi
}

assert_rejects() {
  if validate_inputs "$@" >/dev/null 2>&1; then
    printf 'expected validation to reject: %q\n' "$*" >&2
    return 1
  fi
}

assert_accepts ghostty "$valid_commit" 1
assert_accepts ghostty "$valid_commit" 2
assert_accepts ghostty "$valid_commit" 4
assert_rejects '../ghostty' "$valid_commit" 1
assert_rejects 'ghostty;id' "$valid_commit" 1
assert_rejects ghostty 'b723287' 1
assert_rejects ghostty 'z723287063a6587486566174fa93c51faf3c16e8' 1
assert_rejects ghostty "$valid_commit" 0
assert_rejects ghostty "$valid_commit" 3

printf 'validate-inputs tests passed\n'

#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
bootstrap="$repo_root/scripts/ci/bootstrap-arch.sh"
build="$repo_root/scripts/ci/run-package-build.sh"

if grep -Eq 'sudoers|NOPASSWD|sudo[[:space:]]' "$bootstrap" "$build"; then
  printf 'builder must not receive sudo access\n' >&2
  exit 1
fi
if ! grep -Fq 'makepkg --nodeps --noconfirm --cleanbuild --log' "$build"; then
  printf 'build must use the trusted preinstalled dependency policy\n' >&2
  exit 1
fi
if ! grep -Fq 'blueprint-compiler' "$bootstrap" || ! grep -Fq 'pandoc-cli' "$bootstrap" || ! grep -Fq ' zig' "$bootstrap"; then
  printf 'trusted Ghostty makedepends must be installed in bootstrap\n' >&2
  exit 1
fi

printf 'no-builder-sudo tests passed\n'

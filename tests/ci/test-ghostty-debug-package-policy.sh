#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
pkgbuild="$repo_root/packages/ghostty/PKGBUILD"
srcinfo="$repo_root/packages/ghostty/.SRCINFO"

# makepkg creates a separate debug package when both debug and strip are
# effective. This recipe ships exactly four split packages, so it must override
# only the inherited debug setting and mirror that override in .SRCINFO.
grep -Fxq 'options=(!debug)' "$pkgbuild"
grep -Fxq $'\toptions = !debug' "$srcinfo"

# The split package set and resource-control invocation must remain unchanged.
grep -Fxq 'pkgname=(ghostty ghostty-shell-integration ghostty-terminfo ghostty-nautilus)' "$pkgbuild"
grep -Fq -- '-j1' "$pkgbuild"

printf 'Ghostty debug-package policy tests passed\n'

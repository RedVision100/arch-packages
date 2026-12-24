#!/usr/bin/env bash
# shellcheck disable=SC2016 # Assertions match literal PKGBUILD text.
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
pkgbuild="$repo_root/packages/ghostty/PKGBUILD"
fixture_builder="$repo_root/scripts/ci/build-validation-fixtures.sh"

function_body() {
  local name=$1
  awk -v function_name="$name" '
    $0 == function_name "() {" { in_function = 1 }
    in_function { print }
    in_function && $0 == "}" { exit }
  ' "$pkgbuild"
}

for package_function in package_ghostty package_ghostty-shell-integration package_ghostty-terminfo; do
  function_body "$package_function" | grep -Fxq '  install -Dm0644 -t "$pkgdir/usr/share/licenses/$pkgname/" LICENSE'
done
function_body package_ghostty-nautilus | grep -Fxq "  license=('GPL-2.0-or-later')"

# Fixtures use the pinned upstream MIT license text for every MIT-declared
# split package, while nautilus retains its corresponding GPL declaration.
grep -Fq "Copyright (c) 2024 Mitchell Hashimoto, Ghostty contributors" "$fixture_builder"
grep -Fq 'license=(MIT)' "$fixture_builder"
grep -Fq "  license=('GPL-2.0-or-later')" "$fixture_builder"
for package_function in package_ghostty package_ghostty-shell-integration package_ghostty-terminfo; do
  grep -A8 -F "$package_function() {" "$fixture_builder" | grep -Fxq '  install -Dm0644 "$startdir/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"'
done

printf 'Ghostty split-package license compliance tests passed\n'

#!/usr/bin/env bash
# shellcheck disable=SC2016 # The makepkg child expands positional arguments.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  printf 'usage: %s <output-directory>\n' "$0" >&2
  exit 2
fi

output_dir=$1
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
fixture_dir="$output_dir/validation-fixture"

[[ $output_dir == "$workspace/output" && -d $output_dir && ! -L $output_dir && $(realpath -e -- "$output_dir") == "$workspace/output" ]] || {
  printf 'unsafe output path\n' >&2
  exit 2
}
[[ ! -e $fixture_dir && ! -L $fixture_dir ]] || {
  printf 'validation fixture directory already exists\n' >&2
  exit 2
}
id -u builder >/dev/null 2>&1 || { printf 'builder account is unavailable\n' >&2; exit 2; }

install -d -m 0755 -- "$fixture_dir"
cat >"$fixture_dir/LICENSE" <<'LICENSE'
MIT License

Copyright (c) 2024 Mitchell Hashimoto, Ghostty contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
LICENSE
cat >"$fixture_dir/PKGBUILD" <<'PKGBUILD'
pkgbase=ghostty-validation-fixture
pkgname=(ghostty ghostty-shell-integration ghostty-terminfo ghostty-nautilus)
pkgver=0.0.0.preflight
pkgrel=1
pkgdesc='Synthetic CI validation fixture; never a release artifact'
arch=(x86_64)
url='https://example.invalid/ghostty-validation-fixture'
license=(MIT)
options=(!debug !strip)

package_ghostty() {
  install -Dm0644 /dev/null "$pkgdir/usr/share/ghostty-validation-fixture/marker"
  install -Dm0644 "$startdir/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
}

package_ghostty-shell-integration() {
  pkgdesc='Synthetic shell-integration validation fixture'
  install -Dm0644 /dev/null "$pkgdir/usr/share/ghostty-validation-fixture/shell-integration-marker"
  install -Dm0644 "$startdir/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
}

package_ghostty-terminfo() {
  pkgdesc='Synthetic terminfo validation fixture'
  install -Dm0644 /dev/null "$pkgdir/usr/share/ghostty-validation-fixture/terminfo-marker"
  install -Dm0644 "$startdir/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
}

package_ghostty-nautilus() {
  pkgdesc='Synthetic Nautilus validation fixture'
  license=('GPL-2.0-or-later')
  install -Dm0644 /dev/null "$pkgdir/usr/share/ghostty-validation-fixture/nautilus-marker"
}
PKGBUILD
chown -R root:root -- "$fixture_dir"
chmod -R go-w -- "$fixture_dir"

runuser -u builder -- env -i \
  HOME=/home/builder \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  PKGDEST="$output_dir/packages" \
  SRCDEST="$output_dir/sources" \
  LOGDEST="$output_dir/logs" \
  BUILDDIR="$output_dir/build" \
  XDG_CACHE_HOME="$output_dir/cache" \
  TMPDIR="$output_dir/tmp" \
  bash -c 'cd -- "$1" && makepkg --nodeps --noconfirm --cleanbuild --log' bash "$fixture_dir"

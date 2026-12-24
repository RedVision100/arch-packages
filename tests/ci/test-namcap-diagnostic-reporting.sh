#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
validator="$repo_root/scripts/ci/validate-ghostty-artifacts.sh"
diagnostics="$repo_root/scripts/ci/collect-diagnostics.sh"

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/ci-namcap-reporting.XXXXXX")
trap 'chmod -R u+w -- "$work_dir"; rm -rf -- "$work_dir"' EXIT
workspace="$work_dir/workspace"
fakebin="$work_dir/fakebin"
mkdir -p -- "$workspace/source/packages/ghostty" "$workspace/output/build-source/packages/ghostty" "$workspace/output" "$workspace/release-packages" "$workspace/diagnostics" "$fakebin"
printf 'pkgbase=ghostty\n' >"$workspace/source/packages/ghostty/PKGBUILD"
printf 'pkgbase = ghostty\n' >"$workspace/source/packages/ghostty/.SRCINFO"
cp -- "$workspace/source/packages/ghostty/PKGBUILD" "$workspace/output/build-source/packages/ghostty/PKGBUILD"
cp -- "$workspace/source/packages/ghostty/.SRCINFO" "$workspace/output/build-source/packages/ghostty/.SRCINFO"

packages=(
  ghostty-0.0.0.preflight-1-x86_64.pkg.tar.zst
  ghostty-nautilus-0.0.0.preflight-1-x86_64.pkg.tar.zst
  ghostty-shell-integration-0.0.0.preflight-1-x86_64.pkg.tar.zst
  ghostty-terminfo-0.0.0.preflight-1-x86_64.pkg.tar.zst
)
for package in "${packages[@]}"; do
  : >"$workspace/release-packages/$package"
done

cat >"$fakebin/id" <<'EOF'
#!/usr/bin/env bash
if [[ ${1:-} == -u && (${2:-} == validator || ${2:-} == builder) ]]; then
  printf '99999\n'
else
  exec /usr/bin/id "$@"
fi
EOF
cat >"$fakebin/runuser" <<'EOF'
#!/usr/bin/env bash
shift 3
for index in "$@"; do
  if [[ $index == PATH=* ]]; then
    set -- "${@/#$index/PATH=$FAKEBIN:/${index#PATH=/}}"
    break
  fi
done
exec "$@"
EOF
cat >"$fakebin/chown" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat >"$fakebin/pacman" <<'EOF'
#!/usr/bin/env bash
case ${1:-} in
  -Qqp) for package in "${@:2}"; do basename -- "$package" | sed 's/-0\.0\.0\.preflight-1-x86_64\.pkg\.tar\.zst$//'; done ;;
  -Qip|-Qlp) printf 'mock %s\n' "$2" ;;
  *) exit 2 ;;
esac
EOF
cat >"$fakebin/makepkg" <<'EOF'
#!/usr/bin/env bash
printf 'pkgbase = ghostty\n'
EOF
cat >"$fakebin/namcap" <<'EOF'
#!/usr/bin/env bash
case $(basename -- "$2") in
  ghostty-0.0.0.preflight-1-x86_64.pkg.tar.zst)
    printf 'clean stdout\n'
    ;;
  ghostty-nautilus-0.0.0.preflight-1-x86_64.pkg.tar.zst)
    printf 'ghostty-nautilus E: fixture finding\n'
    ;;
  ghostty-shell-integration-0.0.0.preflight-1-x86_64.pkg.tar.zst)
    printf 'nonzero stderr\n' >&2
    exit 7
    ;;
  ghostty-terminfo-0.0.0.preflight-1-x86_64.pkg.tar.zst)
    exit 9
    ;;
esac
EOF
chmod +x "$fakebin"/{id,runuser,chown,pacman,makepkg,namcap}

set +e
GITHUB_WORKSPACE="$workspace" FAKEBIN="$fakebin" PATH="$fakebin:$PATH" unshare -Ur bash "$validator" "$workspace/source" "$workspace/output/build-source" "$workspace/output"
status=$?
set -e
[[ $status == 1 ]] || {
  printf 'validator must fail closed when namcap has findings or execution failures; got %s\n' "$status" >&2
  exit 1
}

GITHUB_WORKSPACE="$workspace" FAKEBIN="$fakebin" PATH="$fakebin:$PATH" unshare -Ur bash "$diagnostics" "$workspace/output" "$workspace/release-packages" "$workspace/diagnostics"
report="$workspace/diagnostics/validation/namcap.txt"
[[ -f $report && ! -L $report ]] || { printf 'collected namcap report is missing\n' >&2; exit 1; }

grep -Fxq 'Package: ghostty-0.0.0.preflight-1-x86_64.pkg.tar.zst' "$report"
grep -Fxq 'Namcap exit status: 0' "$report"
grep -Fxq 'Validation disposition: clean' "$report"
grep -Fxq 'clean stdout' "$report"
grep -Fxq 'Package: ghostty-nautilus-0.0.0.preflight-1-x86_64.pkg.tar.zst' "$report"
grep -Fxq 'Namcap exit status: 0' "$report"
grep -Fxq 'Validation disposition: error' "$report"
grep -Fxq 'ghostty-nautilus E: fixture finding' "$report"
grep -Fxq 'Package: ghostty-shell-integration-0.0.0.preflight-1-x86_64.pkg.tar.zst' "$report"
grep -Fxq 'Namcap exit status: 7' "$report"
grep -Fxq 'Validation disposition: tool-error' "$report"
grep -Fxq 'nonzero stderr' "$report"
grep -Fxq 'Package: ghostty-terminfo-0.0.0.preflight-1-x86_64.pkg.tar.zst' "$report"
grep -Fxq 'Namcap exit status: 9' "$report"
grep -Fxq 'Validation disposition: tool-error' "$report"

printf 'namcap diagnostic reporting tests passed\n'

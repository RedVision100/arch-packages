#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 4 ]]; then
  printf 'usage: %s <source-directory> <package> <package-jobs> <output-directory>\n' "$0" >&2
  exit 2
fi

source_dir=$1
package=$2
package_jobs=$3
output_dir=$4

case $source_dir in
  "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"/output/build-source) ;;
  *)
    printf 'source directory is outside the trusted checkout location\n' >&2
    exit 2
    ;;
esac
case $package in
  ghostty) package_dir="$source_dir/packages/ghostty" ;;
  *)
    printf 'unsupported package: %s\n' "$package" >&2
    exit 2
    ;;
esac
case $package_jobs in 1|2|4) ;; *) exit 2 ;; esac

if [[ ! -f "$package_dir/PKGBUILD" || ! -f "$package_dir/.SRCINFO" ]]; then
  printf 'required package recipe files are missing\n' >&2
  exit 2
fi

build_log="$output_dir/logs/makepkg.log"
source_log="$output_dir/logs/verifysource.log"
status_file="$output_dir/build-status.txt"

run_as_builder() {
  runuser -u builder -- env -i \
    HOME=/home/builder \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    NPROC="$package_jobs" \
    MAKEFLAGS="-j$package_jobs" \
    PKGDEST="$output_dir/packages" \
    SRCDEST="$output_dir/sources" \
    LOGDEST="$output_dir/logs" \
    BUILDDIR="$output_dir/build" \
    XDG_CACHE_HOME="$output_dir/cache" \
    TMPDIR="$output_dir/tmp" \
    "$@"
}

start_seconds=$SECONDS
set +e
(
  cd -- "$package_dir"
  run_as_builder makepkg --verifysource
) 2>&1 | tee "$source_log"
verify_status=${PIPESTATUS[0]}

if (( verify_status == 0 )); then
  (
    cd -- "$package_dir"
    run_as_builder makepkg --nodeps --noconfirm --cleanbuild --log
  ) 2>&1 | tee "$build_log"
  build_status=${PIPESTATUS[0]}
else
  build_status=$verify_status
fi
set -e

printf 'source_verification_exit_status=%s\n' "$verify_status" >"$status_file"
printf 'build_exit_status=%s\n' "$build_status" >>"$status_file"
printf 'build_duration_seconds=%s\n' "$((SECONDS - start_seconds))" >>"$status_file"

pacman -Qq | LC_ALL=C sort >"$output_dir/pacman-installed-packages-after-build.txt"
exit "$build_status"

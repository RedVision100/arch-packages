#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'usage: %s <output-directory> <stage>\n' "$0" >&2
  exit 2
fi

output_dir=$1
stage=$2
case $stage in
  initial|post-bootstrap|pre-build) ;;
  *)
    printf 'unsupported resource probe stage: %s\n' "$stage" >&2
    exit 2
    ;;
esac

mkdir -p -- "$output_dir"
report="$output_dir/resources-${stage}.txt"

{
  printf 'stage=%s\n' "$stage"
  printf 'timestamp_utc='; date --utc --iso-8601=seconds
  printf 'cpu_count='; nproc
  printf '\n/proc/meminfo\n'
  awk '/MemTotal|MemAvailable|SwapTotal|SwapFree/ { print }' /proc/meminfo
  printf '\ndisk\n'
  df -Pk "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"
  printf '\ncontainer_os\n'
  cat /etc/os-release
} >"$report"

available_ram_kib=$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)
available_disk_kib=$(df -Pk "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}" | awk 'NR == 2 { print $4 }')

case $stage in
  initial)
    # 12 GiB gives substantial headroom over the observed 4.4 GiB build-scope
    # peak and distinguishes the 16 GiB public runner from smaller private ones.
    min_ram_kib=$((12 * 1024 * 1024))
    # The documented 14 GB public runner can meet 10 GiB free before bootstrap.
    min_disk_kib=$((10 * 1024 * 1024))
    ;;
  post-bootstrap|pre-build)
    min_ram_kib=$((10 * 1024 * 1024))
    # Reserve 6 GiB after Arch packages are installed for the source, build tree,
    # logs, and unsigned artifacts; retain the measured report for owner review.
    min_disk_kib=$((6 * 1024 * 1024))
    ;;
esac

if (( available_ram_kib < min_ram_kib )); then
  printf 'available RAM (%s KiB) is below the %s KiB %s threshold\n' "$available_ram_kib" "$min_ram_kib" "$stage" >&2
  exit 1
fi
if (( available_disk_kib < min_disk_kib )); then
  printf 'available disk (%s KiB) is below the %s KiB %s threshold\n' "$available_disk_kib" "$min_disk_kib" "$stage" >&2
  exit 1
fi

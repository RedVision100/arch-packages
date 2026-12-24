#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  printf 'usage: %s <output-directory> <release-directory> <diagnostics-directory>\n' "$0" >&2
  exit 2
fi

output_dir=$1
release_dir=$2
diagnostics_dir=$3
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
validation_dir="$workspace/validation"
provenance_dir="$workspace/provenance"

require_workspace_directory() {
  local path=$1 expected=$2
  [[ $path == "$expected" && -d $path && ! -L $path ]] || {
    printf 'unsafe directory path: %s\n' "$path" >&2
    exit 2
  }
  [[ ! -L $workspace && $(realpath -e -- "$workspace") == "$workspace" ]] || {
    printf 'unsafe workspace path\n' >&2
    exit 2
  }
  [[ $(realpath -e -- "$path") == "$expected" ]] || {
    printf 'unexpected resolved path: %s\n' "$path" >&2
    exit 2
  }
}

builder_pids() {
  local builder_uid=$1 proc uid
  for proc in /proc/[0-9]*; do
    uid=$(awk '/^Uid:/ {print $2; exit}' "$proc/status" 2>/dev/null || true)
    [[ $uid == "$builder_uid" ]] && printf '%s\n' "${proc##*/}"
  done
}

ensure_builder_is_stopped() {
  local builder_uid pid
  builder_uid=$(id -u builder 2>/dev/null) || return 0

  while IFS= read -r pid; do
    kill -TERM "$pid" 2>/dev/null || true
  done < <(builder_pids "$builder_uid")
  sleep 1
  while IFS= read -r pid; do
    kill -KILL "$pid" 2>/dev/null || true
  done < <(builder_pids "$builder_uid")

  if [[ -n $(builder_pids "$builder_uid") ]]; then
    printf 'builder process survived diagnostic collection\n' >&2
    exit 2
  fi
}

(( EUID == 0 )) || {
  printf 'protected diagnostic collection must run as root\n' >&2
  exit 2
}
[[ $diagnostics_dir == "$workspace/diagnostics" && -d $diagnostics_dir && ! -L $diagnostics_dir && $(realpath -e -- "$diagnostics_dir") == "$workspace/diagnostics" ]] || { printf 'protected diagnostics directory is unavailable\n' >&2; exit 2; }
[[ $release_dir == "$workspace/release-packages" && ! -L $release_dir ]] || { printf 'unsafe release path\n' >&2; exit 2; }

output_available=false
if [[ $output_dir == "$workspace/output" && -d $output_dir && ! -L $output_dir && $(realpath -e -- "$output_dir") == "$workspace/output" ]]; then
  output_available=true
fi

ensure_builder_is_stopped
count=0
max_count=32
max_size=$((64 * 1024 * 1024))

copy_regular_evidence() {
  local source=$1 relative=$2 size
  [[ -e $source ]] || return 0
  [[ -f $source && ! -L $source ]] || { printf 'unsafe diagnostic file: %s\n' "$source" >&2; exit 2; }
  size=$(stat -c %s -- "$source")
  (( size <= max_size )) || { printf 'diagnostic file too large: %s\n' "$source" >&2; exit 2; }
  (( ++count <= max_count )) || { printf 'too many diagnostic files\n' >&2; exit 2; }
  install -D -m 0600 -- "$source" "$diagnostics_dir/$relative"
}

if [[ $output_available == true ]]; then
  for file in \
    logs/makepkg.log logs/verifysource.log \
    resources-initial.txt resources-post-bootstrap.txt resources-pre-build.txt resource-samples.tsv \
    pacman-explicit-packages.txt pacman-installed-packages.txt pacman-installed-packages-after-build.txt \
    toolchain-bootstrap.txt build-status.txt; do
    copy_regular_evidence "$output_dir/$file" "$file"
  done
fi
for file in generated.SRCINFO srcinfo-consistency.diff package-metadata.txt package-contents.txt namcap.txt namcap-classification.txt; do
  copy_regular_evidence "$validation_dir/$file" "validation/$file"
done
for file in provenance.txt provenance-status.txt; do
  copy_regular_evidence "$provenance_dir/$file" "provenance/$file"
done
copy_regular_evidence "$release_dir/SHA256SUMS" release-packages/SHA256SUMS
chown -R root:root -- "$diagnostics_dir"

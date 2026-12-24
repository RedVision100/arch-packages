#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'usage: %s <output-directory> <release-directory>\n' "$0" >&2
  exit 2
fi

output_dir=$1
release_dir=$2
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
package_dir="$output_dir/packages"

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
    printf 'builder process survived termination\n' >&2
    exit 2
  fi
}

(( EUID == 0 )) || {
  printf 'protected artifact staging must run as root\n' >&2
  exit 2
}
require_workspace_directory "$output_dir" "$workspace/output"
[[ -d $package_dir && ! -L $package_dir && $(realpath -e -- "$package_dir") == "$workspace/output/packages" ]] || {
  printf 'unsafe package staging path\n' >&2
  exit 2
}
[[ $release_dir == "$workspace/release-packages" && ! -e $release_dir && ! -L $release_dir ]] || {
  printf 'release directory must be absent before protected staging\n' >&2
  exit 2
}

ensure_builder_is_stopped

shopt -s nullglob
entries=("$package_dir"/*)
(( ${#entries[@]} == 4 )) || { printf 'expected four package candidates\n' >&2; exit 1; }
for entry in "${entries[@]}"; do
  name=$(basename -- "$entry")
  [[ -f $entry && ! -L $entry && $name =~ ^(ghostty|ghostty-nautilus|ghostty-shell-integration|ghostty-terminfo)-.+-[0-9]+-x86_64\.pkg\.tar\.(zst|xz|gz|bz2|lz4|lrz|lzo|Z)$ ]] || {
    printf 'unexpected package candidate: %s\n' "$name" >&2
    exit 1
  }
done

# The builder is stopped before these ownership changes, so it has neither a
# writable directory entry nor an open process that can mutate a candidate.
chown root:root -- "$package_dir" "${entries[@]}"
chmod 0700 -- "$package_dir"
chmod 0600 -- "${entries[@]}"

install -d -m 0700 -- "$release_dir"
for entry in "${entries[@]}"; do
  cp --reflink=auto --no-dereference --preserve=mode,timestamps -- "$entry" "$release_dir/$(basename -- "$entry")"
done
chown -R root:root -- "$release_dir"
chmod 0755 -- "$release_dir"
chmod 0644 -- "$release_dir"/*.pkg.tar.*

validate_release_manifest() {
  local release_entries=() entry name
  shopt -s nullglob
  release_entries=("$release_dir"/*)
  (( ${#release_entries[@]} == 4 )) || { printf 'protected release count changed\n' >&2; exit 2; }
  for entry in "${release_entries[@]}"; do
    name=$(basename -- "$entry")
    [[ -f $entry && ! -L $entry && $name =~ ^(ghostty|ghostty-nautilus|ghostty-shell-integration|ghostty-terminfo)-.+-[0-9]+-x86_64\.pkg\.tar\.(zst|xz|gz|bz2|lz4|lrz|lzo|Z)$ ]] || {
      printf 'unsafe protected release candidate: %s\n' "$name" >&2
      exit 2
    }
  done
}

validate_release_manifest

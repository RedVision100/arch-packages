#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 4 ]]; then
  printf 'usage: %s <source-directory> <output-directory> <arch-image-index-digest> <arch-image-amd64-digest>\n' "$0" >&2
  exit 2
fi

source_dir=$1
output_dir=$2
arch_image_index_digest=$3
arch_image_amd64_digest=$4
package_dir="$source_dir/packages/ghostty"
provenance="$output_dir/provenance.txt"
status_file="$output_dir/provenance-status.txt"

install -d -m 0755 -- "$output_dir"
missing_inputs=()
[[ -d "$source_dir/.git" ]] || missing_inputs+=(source/.git)
[[ -f "$package_dir/PKGBUILD" ]] || missing_inputs+=(packages/ghostty/PKGBUILD)
[[ -f "$package_dir/.SRCINFO" ]] || missing_inputs+=(packages/ghostty/.SRCINFO)
command -v git >/dev/null 2>&1 || missing_inputs+=(git)

if (( ${#missing_inputs[@]} != 0 )); then
  {
    printf 'provenance_state=incomplete\n'
    for input in "${missing_inputs[@]}"; do
      printf 'missing_input=%s\n' "$input"
    done
  } >"$provenance"
  cp -- "$provenance" "$status_file"
  printf 'complete=false\n' >>"${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
  exit 0
fi

{
  printf 'provenance_state=complete\n'
  printf 'generated_at_utc='; date --utc --iso-8601=seconds
  printf 'repository=%s\n' "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
  printf 'workflow_ref=%s\n' "${GITHUB_WORKFLOW_REF:?GITHUB_WORKFLOW_REF is required}"
  printf 'workflow_sha=%s\n' "${GITHUB_WORKFLOW_SHA:?GITHUB_WORKFLOW_SHA is required}"
  printf 'requested_packaging_commit=%s\n' "${REQUESTED_PACKAGING_COMMIT:?REQUESTED_PACKAGING_COMMIT is required}"
  printf 'checked_out_packaging_commit='; git -C "$source_dir" rev-parse HEAD
  printf 'arch_image_index_digest=%s\n' "$arch_image_index_digest"
  printf 'arch_image_amd64_manifest_digest=%s\n' "$arch_image_amd64_digest"
  printf 'checkout_action_sha=11d5960a326750d5838078e36cf38b85af677262\n'
  printf 'upload_artifact_action_sha=ea165f8d65b6e75b540449e92b4886f43607fa02\n'
  printf 'package_jobs=%s\n' "${PACKAGE_JOBS:?PACKAGE_JOBS is required}"
  printf 'pkbuild_sha256='; sha256sum "$package_dir/PKGBUILD" | awk '{print $1}'
  printf 'srcinfo_sha256='; sha256sum "$package_dir/.SRCINFO" | awk '{print $1}'
  printf 'runner_os=%s\n' "${RUNNER_OS:?RUNNER_OS is required}"
  printf 'runner_arch=%s\n' "${RUNNER_ARCH:?RUNNER_ARCH is required}"
  printf 'kernel='; uname -srmo
  printf 'zig_version='; (zig version 2>&1 || true) | sed -n '1p'
  printf 'makepkg_version='; (makepkg --version 2>&1 || true) | sed -n '1p'
  printf 'pacman_version='; (pacman --version 2>&1 || true) | sed -n '1p'
  printf 'namcap_version='; (namcap --version 2>&1 || true) | sed -n '1p'
  if [[ -f $output_dir/build-status.txt ]]; then
    cat "$output_dir/build-status.txt"
  fi
} >"$provenance"
printf 'provenance_state=complete\n' >"$status_file"
printf 'complete=true\n' >>"${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

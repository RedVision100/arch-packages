#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 4 ]]; then
  printf 'usage: %s <trusted-source-directory> <output-directory> <arch-image-index-digest> <arch-image-amd64-digest>\n' "$0" >&2
  exit 2
fi

source_dir=$1
output_dir=$2
arch_image_index_digest=$3
arch_image_amd64_digest=$4
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
package_dir="$source_dir/packages/ghostty"
release_dir="$workspace/release-packages"
verified_inputs="$workspace/verified-inputs.txt"
provenance_dir="$workspace/provenance"
provenance="$provenance_dir/provenance.txt"
status_file="$provenance_dir/provenance-status.txt"

source_available=false
if [[ $source_dir == "$workspace/source" && -d $source_dir && ! -L $source_dir && $(realpath -e -- "$source_dir") == "$workspace/source" ]]; then
  source_available=true
elif [[ $source_dir != "$workspace/source" || -L $source_dir || -e $source_dir ]]; then
  printf 'unsafe trusted source path\n' >&2
  exit 2
fi
output_available=false
if [[ $output_dir == "$workspace/output" && -d $output_dir && ! -L $output_dir && $(realpath -e -- "$output_dir") == "$workspace/output" ]]; then
  output_available=true
elif [[ $output_dir != "$workspace/output" || -L $output_dir || -e $output_dir ]]; then
  printf 'unsafe output path\n' >&2
  exit 2
fi
[[ ! -e $provenance_dir && ! -L $provenance_dir ]] || {
  printf 'provenance directory must be absent before generation\n' >&2
  exit 2
}
install -d -m 0700 -- "$provenance_dir"
chown root:root -- "$provenance_dir"

missing_inputs=()
[[ $source_available == true ]] || missing_inputs+=(source)
[[ $output_available == true ]] || missing_inputs+=(output)
[[ -d "$source_dir/.git" && ! -L "$source_dir/.git" ]] || missing_inputs+=(source/.git)
[[ -f "$package_dir/PKGBUILD" && ! -L "$package_dir/PKGBUILD" ]] || missing_inputs+=(packages/ghostty/PKGBUILD)
[[ -f "$package_dir/.SRCINFO" && ! -L "$package_dir/.SRCINFO" ]] || missing_inputs+=(packages/ghostty/.SRCINFO)
[[ -f "$verified_inputs" && ! -L "$verified_inputs" ]] || missing_inputs+=(verified-inputs.txt)
command -v git >/dev/null 2>&1 || missing_inputs+=(git)

checked_out_packaging_commit=
if [[ -d "$source_dir/.git" ]] && command -v git >/dev/null 2>&1; then
  if ! checked_out_packaging_commit=$(git -C "$source_dir" rev-parse HEAD 2>/dev/null); then
    missing_inputs+=(git-revision)
  fi
fi

if (( ${#missing_inputs[@]} != 0 )); then
  {
    printf 'provenance_state=incomplete\n'
    for input in "${missing_inputs[@]}"; do
      printf 'missing_input=%s\n' "$input"
    done
  } >"$provenance"
  cp --no-dereference -- "$provenance" "$status_file"
  printf 'complete=false\n' >>"${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
  exit 0
fi

# A successful protected staging step without validation checksums is an
# incomplete package evidence set, not a provenance-generation error. Record
# it explicitly so the upload gate remains closed through complete=false.
if [[ -d $release_dir && ! -L $release_dir ]] && compgen -G "$release_dir/*.pkg.tar.*" >/dev/null && [[ ! -f "$release_dir/SHA256SUMS" || -L "$release_dir/SHA256SUMS" ]]; then
  {
    printf 'provenance_state=incomplete\n'
    printf 'missing_input=release-packages/SHA256SUMS\n'
  } >"$provenance"
  cp --no-dereference -- "$provenance" "$status_file"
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
  printf 'checked_out_packaging_commit=%s\n' "$checked_out_packaging_commit"
  cat "$verified_inputs"
  printf 'arch_image_index_digest=%s\n' "$arch_image_index_digest"
  printf 'arch_image_amd64_manifest_digest=%s\n' "$arch_image_amd64_digest"
  printf 'checkout_action_sha=11d5960a326750d5838078e36cf38b85af677262\n'
  printf 'upload_artifact_action_sha=ea165f8d65b6e75b540449e92b4886f43607fa02\n'
  printf 'package_jobs=%s\n' "${PACKAGE_JOBS:?PACKAGE_JOBS is required}"
  if [[ ${SYNTHETIC_FIXTURE:-false} == true ]]; then
    printf 'synthetic_fixture=true\n'
  fi
  printf 'trusted_pkbuild_sha256='; sha256sum "$package_dir/PKGBUILD" | awk '{print $1}'
  printf 'trusted_srcinfo_sha256='; sha256sum "$package_dir/.SRCINFO" | awk '{print $1}'
  printf 'runner_os=%s\n' "${RUNNER_OS:?RUNNER_OS is required}"
  printf 'runner_arch=%s\n' "${RUNNER_ARCH:?RUNNER_ARCH is required}"
  printf 'kernel='; uname -srmo
  printf 'zig_version='; (zig version 2>&1 || true) | sed -n '1p'
  printf 'makepkg_version='; (makepkg --version 2>&1 || true) | sed -n '1p'
  printf 'pacman_version='; (pacman --version 2>&1 || true) | sed -n '1p'
  printf 'namcap_version='; (namcap --version 2>&1 || true) | sed -n '1p'
  if [[ -d $release_dir && ! -L $release_dir ]] && compgen -G "$release_dir/*.pkg.tar.*" >/dev/null; then
    [[ -f "$release_dir/SHA256SUMS" && ! -L "$release_dir/SHA256SUMS" ]] || {
      printf 'protected package checksums are missing\n' >&2
      exit 2
    }
    (cd "$release_dir" && sha256sum -- *.pkg.tar.*) | LC_ALL=C sort | diff -u "$release_dir/SHA256SUMS" -
    printf 'package_artifact_sha256s\n'
    (cd "$release_dir" && sha256sum -- *.pkg.tar.*) | LC_ALL=C sort
  fi
} >"$provenance"
printf 'provenance_state=complete\n' >"$status_file"
printf 'complete=true\n' >>"${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

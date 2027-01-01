#!/usr/bin/env bash
# shellcheck disable=SC2016 # bash -c snippets expand positional arguments in the child shell.
set -euo pipefail

if [[ $# -ne 3 ]]; then
  printf 'usage: %s <trusted-source-directory> <build-source-directory> <output-directory>\n' "$0" >&2
  exit 2
fi

trusted_source_dir=$1
build_source_dir=$2
output_dir=$3
workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
trusted_package_dir="$trusted_source_dir/packages/ghostty"
package_dir="$build_source_dir/packages/ghostty"
validation_dir="$workspace/validation"
validator_report_dir="$workspace/validator-reports"
validator_work_dir="$workspace/validator-work"
release_dir="$workspace/release-packages"
package_dir_out="$release_dir"

[[ ! -e $validation_dir && ! -L $validation_dir ]] || {
  printf 'validation directory must be absent before protected validation\n' >&2
  exit 2
}
[[ ! -e $validator_report_dir && ! -L $validator_report_dir ]] || {
  printf 'validator report directory must be absent before validation\n' >&2
  exit 2
}
[[ ! -e $validator_work_dir && ! -L $validator_work_dir ]] || {
  printf 'validator work directory must be absent before validation\n' >&2
  exit 2
}
install -d -m 0700 -- "$validation_dir"
chown root:root -- "$validation_dir"
install -d -m 0700 -- "$validator_report_dir"
chown validator:validator -- "$validator_report_dir"
install -d -m 0700 -- "$validator_work_dir/home" "$validator_work_dir/build" "$validator_work_dir/sources" "$validator_work_dir/packages" "$validator_work_dir/logs" "$validator_work_dir/cache" "$validator_work_dir/tmp"
chown -R validator:validator -- "$validator_work_dir"

[[ $trusted_source_dir == "$workspace/source" && -d $trusted_source_dir && ! -L $trusted_source_dir && $(realpath -e -- "$trusted_source_dir") == "$workspace/source" ]] || {
  printf 'unsafe trusted source path\n' >&2
  exit 2
}
[[ $build_source_dir == "$workspace/output/build-source" && -d $build_source_dir && ! -L $build_source_dir && $(realpath -e -- "$build_source_dir") == "$workspace/output/build-source" ]] || {
  printf 'unsafe build source path\n' >&2
  exit 2
}
[[ $output_dir == "$workspace/output" && -d $output_dir && ! -L $output_dir && $(realpath -e -- "$output_dir") == "$workspace/output" ]] || {
  printf 'unsafe output path\n' >&2
  exit 2
}
[[ $release_dir == "$workspace/release-packages" && ! -L $release_dir && -d $release_dir && $(realpath -e -- "$release_dir") == "$workspace/release-packages" ]] || {
  printf 'protected release directory is unavailable\n' >&2
  exit 2
}
id -u validator >/dev/null 2>&1 || { printf 'validator account is unavailable\n' >&2; exit 2; }

if [[ ! -f "$trusted_package_dir/PKGBUILD" || ! -f "$trusted_package_dir/.SRCINFO" || ! -f "$package_dir/PKGBUILD" || ! -f "$package_dir/.SRCINFO" ]]; then
  printf 'Ghostty package recipe files are missing\n' >&2
  exit 2
fi

mapfile -t packages < <(find "$package_dir_out" -maxdepth 1 -type f -name '*.pkg.tar.*' -print | LC_ALL=C sort)
if (( ${#packages[@]} != 4 )); then
  printf 'expected exactly four unsigned Ghostty split packages; found %s\n' "${#packages[@]}" >&2
  printf '%s\n' "${packages[@]}" >&2
  exit 1
fi

builder_pids() {
  local builder_uid=$1 proc uid
  for proc in /proc/[0-9]*; do
    uid=$(awk '/^Uid:/ {print $2; exit}' "$proc/status" 2>/dev/null || true)
    [[ $uid == "$builder_uid" ]] && printf '%s\n' "${proc##*/}"
  done
}

ensure_validator_is_stopped() {
  local validator_uid pid
  validator_uid=$(id -u validator)
  while IFS= read -r pid; do
    kill -TERM "$pid" 2>/dev/null || true
  done < <(builder_pids "$validator_uid")
  sleep 1
  while IFS= read -r pid; do
    kill -KILL "$pid" 2>/dev/null || true
  done < <(builder_pids "$validator_uid")
  [[ -z $(builder_pids "$validator_uid") ]] || {
    printf 'validator process survived report collection\n' >&2
    exit 2
  }
}

run_as_validator() {
  runuser -u validator -- env -i \
    HOME="$validator_work_dir/home" \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    BUILDDIR="$validator_work_dir/build" \
    SRCDEST="$validator_work_dir/sources" \
    PKGDEST="$validator_work_dir/packages" \
    LOGDEST="$validator_work_dir/logs" \
    XDG_CACHE_HOME="$validator_work_dir/cache" \
    TMPDIR="$validator_work_dir/tmp" \
    "$@"
}

if ! actual_names=$(run_as_validator pacman -Qqp "${packages[@]}" | LC_ALL=C sort); then
  printf 'validator package-name inspection failed\n' >&2
  exit 1
fi
expected_names=$'ghostty\nghostty-nautilus\nghostty-shell-integration\nghostty-terminfo'
if [[ $actual_names != "$expected_names" ]]; then
  printf 'unexpected Ghostty split-package set:\n%s\n' "$actual_names" >&2
  exit 1
fi

if ! run_as_validator bash -c 'cd -- "$1" && makepkg --printsrcinfo' bash "$package_dir" >"$validation_dir/generated.SRCINFO"; then
  printf 'validator could not generate .SRCINFO\n' >&2
  exit 1
fi
if ! diff -u "$trusted_package_dir/.SRCINFO" "$validation_dir/generated.SRCINFO" >"$validation_dir/srcinfo-consistency.diff"; then
  printf 'generated .SRCINFO differs from the trusted recipe; see validation/srcinfo-consistency.diff\n' >&2
  exit 1
fi

namcap_errors=0
for package in "${packages[@]}"; do
  name=$(basename -- "$package")
  metadata_report="$validator_report_dir/$name.metadata.txt"
  contents_report="$validator_report_dir/$name.contents.txt"
  namcap_stdout_report="$validator_report_dir/$name.namcap.stdout.txt"
  namcap_stderr_report="$validator_report_dir/$name.namcap.stderr.txt"
  namcap_status_report="$validator_report_dir/$name.namcap-status.txt"
  namcap_disposition_report="$validator_report_dir/$name.namcap-disposition.txt"
  if ! run_as_validator bash -c 'pacman -Qip -- "$1" > "$2"' bash "$package" "$metadata_report"; then
    printf 'validator package-metadata inspection failed for %s\n' "$name" >&2
    exit 1
  fi
  if ! run_as_validator bash -c 'pacman -Qlp -- "$1" > "$2"' bash "$package" "$contents_report"; then
    printf 'validator package-contents inspection failed for %s\n' "$name" >&2
    exit 1
  fi
  if run_as_validator bash -c 'namcap -- "$1" > "$2" 2> "$3"' bash "$package" "$namcap_stdout_report" "$namcap_stderr_report"; then
    namcap_status=0
  else
    namcap_status=$?
  fi
  if grep -Eq '(^|[[:space:]])E:' "$namcap_stdout_report" "$namcap_stderr_report"; then
    classification=error
    namcap_errors=1
  elif grep -Eq '(^|[[:space:]])W:' "$namcap_stdout_report" "$namcap_stderr_report"; then
    classification=warning
  elif (( namcap_status != 0 )); then
    classification=tool-error
    namcap_errors=1
  else
    classification=clean
  fi
  printf '%s\n' "$namcap_status" >"$namcap_status_report"
  printf '%s\n' "$classification" >"$namcap_disposition_report"
  printf '%s\t%s\n' "$name" "$classification" >>"$validator_report_dir/namcap-classification.txt"
done

ensure_validator_is_stopped
: >"$validation_dir/package-metadata.txt"
: >"$validation_dir/package-contents.txt"
: >"$validation_dir/namcap.txt"
: >"$validation_dir/namcap-classification.txt"
for package in "${packages[@]}"; do
  name=$(basename -- "$package")
  for kind in metadata contents; do
    report="$validator_report_dir/$name.$kind.txt"
    [[ -f $report && ! -L $report ]] || { printf 'unsafe validator report: %s\n' "$report" >&2; exit 2; }
    cat "$report" >>"$validation_dir/package-$kind.txt"
  done
  namcap_stdout_report="$validator_report_dir/$name.namcap.stdout.txt"
  namcap_stderr_report="$validator_report_dir/$name.namcap.stderr.txt"
  namcap_status_report="$validator_report_dir/$name.namcap-status.txt"
  namcap_disposition_report="$validator_report_dir/$name.namcap-disposition.txt"
  for report in "$namcap_stdout_report" "$namcap_stderr_report" "$namcap_status_report" "$namcap_disposition_report"; do
    [[ -f $report && ! -L $report ]] || { printf 'unsafe validator report: %s\n' "$report" >&2; exit 2; }
  done
  printf '\n' >>"$validation_dir/package-metadata.txt"
  printf '\n' >>"$validation_dir/package-contents.txt"
  {
    printf 'Package: %s\n' "$name"
    printf 'Namcap exit status: '
    cat "$namcap_status_report"
    printf 'Validation disposition: '
    cat "$namcap_disposition_report"
    printf 'Standard output:\n'
    cat "$namcap_stdout_report"
    printf 'Standard error:\n'
    cat "$namcap_stderr_report"
    printf '\n'
  } >>"$validation_dir/namcap.txt"
done
[[ -f "$validator_report_dir/namcap-classification.txt" && ! -L "$validator_report_dir/namcap-classification.txt" ]] || {
  printf 'unsafe validator classification report\n' >&2
  exit 2
}
cat "$validator_report_dir/namcap-classification.txt" >"$validation_dir/namcap-classification.txt"
chown -R root:root -- "$validation_dir"

if (( namcap_errors != 0 )); then
  printf 'namcap reported error findings or failed to run\n' >&2
  exit 1
fi
if ! (cd "$release_dir" && sha256sum -- "${packages[@]##*/}") | LC_ALL=C sort >"$release_dir/SHA256SUMS"; then
  printf 'protected package checksum generation failed\n' >&2
  exit 1
fi

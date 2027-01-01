#!/usr/bin/env bash
set -euo pipefail
repo=RedVision100/arch-packages
commit=71ef4888c9d2da3acddd1c3c8f8c3fae930fe45f
run=51583827557
[[ ${PACKAGING_COMMIT:?} == "$commit" ]]
root=$PWD
mkdir "$1/inputs"
cd "$1/inputs"
mkdir official
api="repos/$repo/actions"
gh api "$api/runs/$run" | jq -e --arg sha "$commit" --arg repo "$repo" '
  select(.head_repository.full_name == $repo and .head_sha == $sha and
    .run_attempt == 1 and .head_branch == "main" and .event == "workflow_dispatch" and
    .path == ".github/workflows/ghostty-build.yml" and .conclusion == "success") |
  {id, head_sha, path, run_attempt, conclusion, html_url}' >../build.json
cat ../build.json
fetch() {
  local id=$1 suffix=$2 digest=$3
  gh api "$api/artifacts/$id" | jq -e --arg name "ghostty-$commit-$suffix" --arg run "$run" \
    'select(.name == $name and (.workflow_run.id | tostring) == $run and .expired == false) | {id,name,expires_at}'
  gh api "$api/artifacts/$id/zip" >"$id.zip"
  printf '%s  %s.zip\n' "$digest" "$id" | sha256sum --check --strict
  unzip -q "$id.zip" -d "$suffix"
}
fetch 17767497627 unsigned-packages 3f76356afd98a2c8fbe9a78fa63b4e90c5b8333833fc8afbc13e585d64296b34
fetch 17768505470 diagnostics fe489f3008a07613b1797fe69858a6a43c4269a635281a406d1c32635355d7d2
p=diagnostics/provenance/provenance.txt
# Pin the complete owner-retained record, not only its self-reported revision.
echo 'b61c36e5c439f050efbd52b21887330f9b1ae4b9e61ea0871f0448d45cfe1598  diagnostics/provenance/provenance.txt' | sha256sum -c
grep -Fx 'provenance_state=complete' "$p"
for field in workflow_sha requested_packaging_commit verified_packaging_commit checked_out_packaging_commit; do
  grep -Fx "$field=$commit" "$p"
done
for file in PKGBUILD .SRCINFO; do
  field=pkbuild
  if [[ $file == .SRCINFO ]]; then field=srcinfo; fi
  hash=$(sha256sum "$root/packages/ghostty/$file" | cut -d' ' -f1)
  grep -Fx "verified_${field}_sha256=$hash" "$p"
done
grep -Fx 'source_verification_exit_status=0' diagnostics/build-status.txt
grep -Fx 'build_exit_status=0' diagnostics/build-status.txt
bash "$root/scripts/ci/check-ghostty-sums.sh" unsigned-packages diagnostics/release-packages/SHA256SUMS "$p" | tee ../SHA256SUMS
cp "$p" ../provenance.txt

cd official
get() { curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 -o "$1" "https://pkgs.omarchy.org/stable/x86_64/$1"; }
keyring=omarchy-keyring-20261203-2-any.pkg.tar.zst
get "$keyring"
echo "a931412ec90e676bba5c22d3a17435df47850e6e5664c23e24daec83446998ab  $keyring" | sha256sum -c
tar --zstd -xOf "$keyring" usr/share/pacman/keyrings/omarchy.gpg | gpg --batch --dearmor >omarchy.gpg
for name in ghostty ghostty-{nautilus,shell-integration,terminfo}; do
  file=$name-1.4.0-2-x86_64.pkg.tar.zst
  get "$file"
  get "$file.sig"
  gpgv --keyring ./omarchy.gpg --status-fd 1 "$file.sig" "$file" | grep -F '[GNUPG:] VALIDSIG 40DFB630FF42BCFFB047046CF0134EE680CAC571 '
done
sha256sum -- ghostty-*.zst | tee ../../official.SHA256SUMS

# Clean-build plan and local investigation record

## Local build status

Local Ghostty compilation is closed. Four authorized clean-build attempts produced no package artifacts. Attempts three and four both reached `251/255` Zig build steps, then the kernel global OOM killer terminated Zig/Clang while compiling glslang `SPIRV/doc.cpp`.

The fourth attempt used the explicit `zig build -j1` correction in packaging commit `b723287063a6587486566174fa93c51faf3c16e8`; it still exhausted host memory and swap. No further local build, swap, zram, compiler-setting, or system-configuration change is authorized.

Retained nonsecret evidence is under `release-artifacts/ghostty/x86_64/1.4.1.r6.g5245f09-1/`:

- `build-attempt-1-prepare-failure.log`
- `build-attempt-2.log`
- `build-attempt-3.log`
- `build-attempt-4-invocation-failure.log`
- `build-attempt-4.log`

The base chroot, working chroots, source cache, and diagnostic artifacts remain retained pending separate cleanup approval. Generated packages and repository databases remain excluded from Git history.

## Superseded local workflow

The local clean-chroot workflow used `devtools`, `namcap`, `/var/lib/archbuild/extra-x86_64/root`, and `makechrootpkg`. It was an approved diagnostic path, not a release. It must not be retried without a new owner decision.

Its source integrity findings remain applicable: the pinned Ghostty archive has no Git submodule entries, carries the required build metadata, and declares pinned Zig dependencies. The PKGBUILD continues to pin the upstream commit and archive SHA256 checksum.

## Centralized GitHub Actions path

The repository is the central public CI infrastructure for approved public package recipes. The initial Ghostty workflow is manual-only and builds the exact owner-supplied 40-character packaging commit on a GitHub-hosted `ubuntu-24.04` runner inside a digest-pinned official Arch `base-devel` container.

The CI job is an unsigned evidence build only. It:

1. validates the package allowlist and dispatch inputs, requiring the requested packaging commit to equal the trusted workflow revision;
2. verifies the checked-out packaging commit and clean tree;
3. records runner resources and Arch toolchain/dependency inventories;
4. installs the reviewed Ghostty dependency allowlist in the ephemeral container, then performs `makepkg --verifysource` and one clean non-root `makepkg --nodeps` build;
5. records logs and resource samples even on failure;
6. validates successful split packages with package metadata, contents, `.SRCINFO`, and `namcap` checks;
7. uploads unsigned packages, SHA256 checksums, validation output, and provenance for 14 days.

No CI cache, retry loop, signing key, secret, deployment credential, installation, release publication, or Pages deployment is allowed. CI uses rolling Arch repositories, so a successful build is not a bit-for-bit reproducibility claim.

## First successful CI-build follow-up

After a successful workflow run, the owner reviews the unsigned artifacts, checksums, provenance, and validation reports. Installation and rollback acceptance remain manual and require separate owner approval. Local YubiKey-backed signing and any signed repository publication remain separate approval gates.

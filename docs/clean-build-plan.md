# Building and validating packages

Ghostty is built using the manual GitHub Actions workflow in this repository. It uses a digest-pinned Arch Linux build container and an exact packaging commit. Source archives are pinned by SHA-256, and Zig dependencies are pinned by the source project.

## Build and validation checks

1. Verify the requested packaging revision and source checksums.
2. Install the required build dependencies in the isolated container.
3. Run a clean build as an unprivileged user.
4. Validate the expected split-package names, metadata, contents, licensing and `.SRCINFO` consistency.
5. Inspect packages with `namcap` and record build provenance and SHA-256 checksums.
6. Retain unsigned packages and diagnostic logs as time-limited CI artifacts.

A separate validation preflight uses synthetic packages to exercise the validation pipeline; those packages are never distributed.

For production packages, run [lifecycle acceptance](release-process.md#lifecycle-acceptance) separately. It does not invoke the builder. New `SHA256SUMS` and provenance entries use filenames relative to the package directory; run `sha256sum -c SHA256SUMS` alongside the four archives.

CI uses rolling Arch Linux package repositories. A successful build does not by itself establish bit-for-bit reproducibility.

## Status

The Ghostty build and validation pipeline has completed successfully. See [issue #2](https://github.com/RedVision100/arch-packages/issues/2) for the technical record. CI artifacts are not public releases; maintainer acceptance, signing and publication are separate steps.

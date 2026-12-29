# Releases

Packages are built and validated in CI, then reviewed, signed and published separately. Successful CI builds are not releases.

## Build and review

The manual GitHub Actions workflow retains unsigned packages, SHA-256 checksums, provenance, resource reports, logs and validation results for 14 days. Review the exact packaging and source revisions, package metadata and contents, `.SRCINFO`, `namcap` results and artifact hashes before accepting a build.

The intended package set and rollback procedure must be tested before release signing. CI artifacts are never installed or published automatically.

## Signing and publication

The maintainer approves the exact release record before signing and separately before publication. Packages, the repository database and a release manifest are signed outside CI and verified before distribution. See the [signing design](signing-distribution-design.md) for the trust model and [release records](release-records/README.md) for the public provenance format.

Private signing keys and recovery material are never stored in Git, CI or the public distribution service.

## Upgrades and rollback

After replacing Ghostty packages, fully exit and restart Ghostty so the new executable is loaded. See [Ghostty clipboard feature](ghostty-custom-fork.md) for details.

Retain matching signed packages, database and manifest for at least three releases. A rollback restores a verified complete release set without overwriting previous artifacts, with maintainer approval and post-restoration validation.

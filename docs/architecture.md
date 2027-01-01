# Architecture

This repository contains Arch Linux package recipes, GitHub Actions workflows, tests and documentation. Published packages, repository databases and signatures are kept outside the source repository.

## Builds

Ghostty is currently the supported target. Builds are started manually against an exact packaging commit on a GitHub-hosted runner using a pinned Arch Linux container. The workflow verifies the source, builds as an unprivileged user and checks the expected split packages.

Build inputs and validation scripts are protected from modification by the package builder. Completed artifacts are staged separately, inspected by an unprivileged validator, and accompanied by checksums and build provenance. Diagnostic uploads are bounded and exclude source, cache and build trees.

CI produces unsigned artifacts only. A separate manual [lifecycle acceptance](release-process.md#lifecycle-acceptance) job can install retained packages only inside a disposable Arch container on a GitHub-hosted runner. CI has no release signing keys or deployment authority.

## Distribution

The planned `redvision` package repository will distribute signed packages and signed repository databases. The public signing key must be verified independently; the hosting service is not itself a trust anchor. Releases require maintainer review, installation and rollback validation, and separate approval for signing and publication.

The latest three complete signed release sets will be retained for rollback. Public provenance records will be retained separately. See the [release process](release-process.md) and [signing design](signing-distribution-design.md) for more information.

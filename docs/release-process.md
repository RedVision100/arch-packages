# Release, signing, installation, and rollback

## Approval gates

No package build, installation, key operation, signature, Pages deployment, or publication is authorized by this repository alone.

The GitHub Actions workflow creates unsigned, time-limited build evidence only. A successful CI run does not authorize installation, signing, a GitHub Release, GitHub Pages, or repository publication. The owner must approve the exact release record before signing and again before publication. The record must identify the source commit, packaging revision, artifact hashes, validation outcome, database checksum, and release manifest.

## CI artifact handling

The manual Ghostty workflow uploads unsigned packages, SHA256 checksums, provenance, resource reports, build logs, and validation output for 14 days. The builder receives a read-only recipe tree and dedicated makepkg working directories. Package archives are copied to a root-owned protected release directory, then inspected by an unprivileged validator and hashed there; the upload selects only those exact protected candidates. Diagnostics begin with an early protected status record and are later supplemented from an explicit, size-bounded regular-file allowlist; they never recursively include builder-owned source, cache, build, or package-staging trees. The owner must independently retain any evidence required beyond that period.

Before an owner accepts an unsigned CI artifact, review the exact packaging commit, PKGBUILD and `.SRCINFO` hashes, source verification result, package metadata and contents, `namcap` classification, artifact checksums, and build provenance. CI uses a rolling Arch package set; its result is not a bit-for-bit reproducibility guarantee.

## Installation and rollback acceptance

Installation remains a separate manual acceptance step after artifact review. Test the intended package set and the removal/rollback procedure in an owner-approved environment before release signing. Do not install artifacts automatically from CI and do not configure `[redvision]` before the signing and repository-publication approvals.

After replacing Ghostty packages, terminate any existing Ghostty GTK single-instance process and launch it again before feature acceptance. A process whose executable resolves as `/usr/bin/ghostty (deleted)` continues running the prior binary and can make newly installed actions appear unavailable. This is a stale-process lifecycle condition, not evidence of a package or feature defect.

## Signing model

Packages and the repository database are signed locally by the owner only after the separately approved YubiKey-backed OpenPGP setup has a verified signing-capable key or signing subkey. A YubiKey containing authentication-only material is not sufficient. `repo-add` will be used with signature verification and database signing; package signatures are included in the database where supported. See [signing and distribution design](signing-distribution-design.md).

CI and GitHub Pages must never receive a signing key, PIN, recovery material, YubiKey access, OIDC credential, or signing capability. Do not add these values to GitHub Secrets.

## Recovery and revocation

Before first production signing, the owner must approve a nonsecret operational record defining encrypted and access-controlled recovery storage, revocation-certificate custody, replacement-key transition, public-key bootstrap, client trust migration, compromise declaration, and emergency repository withdrawal. This repository records only nonsecret references and responsibilities.

## Rollback

A rollback restores a retained matching package set, signatures, repository database, and signed manifest. It must not overwrite historical artifacts. It requires explicit owner approval and a post-restoration verification record.

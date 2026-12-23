# Release, signing, and rollback

## Approval gates

No package build, key operation, signature, Pages deployment, or publication is authorized by this repository alone.

The owner must approve the exact release record before signing and again before publication. The record must identify the source commit, packaging revision, artifact hashes, validation outcome, database checksum, and release manifest.

## Signing model

Packages and the repository database are signed locally by the owner using the separately approved YubiKey-backed OpenPGP setup. `repo-add` will be used with signature verification and database signing; package signatures are included in the database where supported.

CI and GitHub Pages must never receive a signing key, PIN, recovery material, YubiKey access, or signing capability. Do not add these values to GitHub Secrets.

## Recovery and revocation

Before first production signing, the owner must approve a nonsecret operational record defining encrypted and access-controlled recovery storage, revocation-certificate custody, replacement-key transition, public-key bootstrap, client trust migration, compromise declaration, and emergency repository withdrawal. This repository records only nonsecret references and responsibilities.

## Rollback

A rollback restores a retained matching package set, signatures, repository database, and signed manifest. It must not overwrite historical artifacts. It requires explicit owner approval and a post-restoration verification record.

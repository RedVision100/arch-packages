# Architecture

## Boundaries

The source repository contains package recipes, documentation, static validation, and lightweight release provenance. It never contains generated packages, repository databases, detached signatures, private keys, PINs, recovery material, or Budget artifacts/source.

The eventual public distribution endpoint is a separate GitHub Pages deployment artifact for `redvision/x86_64`. Pages is an availability transport, not a trust anchor. Pacman verifies package and database signatures using a client-trusted public key.

## Build and release sequence

1. Review the exact approved application commit and immutable packaging revision.
2. Build once in an approved clean Arch chroot; retain nonsecret build evidence.
3. Perform package metadata and appropriate validation. A reproducibility claim requires separate evidence; one clean build alone is not independent reproducibility verification.
4. The owner reviews the exact release manifest, checksums, provenance, and validation record.
5. Only after explicit approval, the owner signs each package and the repository database locally with the approved YubiKey-backed signing setup.
6. Publish the signed package set, database, signatures, and manifest as a Pages deployment artifact after separate explicit approval.

GitHub Actions may eventually perform steps 1–3 without signing or publishing authority. It must contain no private signing material.

## Retention

Retain the newest three published releases for each public application, including matching packages, signatures, database state, and manifest. Retain lightweight provenance indefinitely: source and packaging revisions, artifact checksums, build environment identity, validation result, approval reference, and signer fingerprint.

## Open security design

Signing-key hierarchy, YubiKey configuration, recovery-material location, revocation procedure details, and key rollover remain owner-only decisions pending separate approval. SEC-017 applies: recovery material must be encrypted and access-controlled; no plaintext static secrets in Git, CI, documentation, or logs.

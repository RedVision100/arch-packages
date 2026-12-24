# Architecture

## Boundaries

The source repository contains package recipes, centralized GitHub Actions build infrastructure, documentation, static validation, and lightweight release provenance. It never contains generated packages, repository databases, detached signatures, private keys, PINs, recovery material, or Budget artifacts/source.

The eventual public distribution endpoint is a separate GitHub Pages deployment artifact for `redvision/x86_64`. Pages is an availability transport, not a trust anchor. Pacman verifies package and database signatures using a client-trusted public key.

## Centralized CI build boundary

`arch-packages` is the central public CI infrastructure for approved public package recipes. The initial Ghostty build uses a manual-only workflow on a GitHub-hosted `ubuntu-24.04` runner and an immutable-digest-pinned official Arch `base-devel` container. The workflow validates an exact packaging commit, checks out that commit without persisted credentials, builds as a non-root user, and records nonsecret evidence.

The reusable workflow accepts only an explicit package allowlist. Ghostty is the only enabled target. Encrypted Linux Backup may be added after its approved package recipe exists. Budget remains private: this public repository must not contain Budget source, artifacts, release metadata, or a workflow that exposes it.

CI performs no signing, installation, deployment, release publication, or Pages publication. It holds no secrets, OpenPGP keys, YubiKey access, PINs, recovery material, OIDC permission, or release/deployment permission. GitHub Actions artifacts are unsigned build evidence, not packages approved for installation or distribution.

The trusted checkout and copied recipe tree remain root-owned and read-only to the builder; only supported makepkg source, build, cache, temporary, log, and package-output directories are builder-writable. After the non-root build exits, trusted root-owned CI scripts terminate remaining builder processes and accept only four regular Ghostty package archives with expected names. They copy candidates to a root-owned protected release directory, then run archive inspection and `namcap` as an unprivileged validator with read-only candidate access. Trusted scripts copy validator reports, generate checksums and provenance from the protected candidates, and upload only those files. Protected early diagnostic status is initialized before target checkout; later diagnostics are copied through a bounded regular-file allowlist into the same root-owned evidence directory. Source, cache, build, and package-staging trees are never recursively uploaded.

## Build and release sequence

1. Review the exact approved application commit and immutable packaging revision.
2. Manually dispatch one approved clean Arch CI build for the exact packaging commit; retain nonsecret logs, resources, checksums, provenance, and validation evidence.
3. Perform package metadata and appropriate validation. A reproducibility claim requires separate evidence; one clean build against rolling Arch repositories alone is not independent bit-for-bit reproducibility verification.
4. The owner reviews the exact unsigned artifacts, checksums, provenance, validation record, and manual installation/rollback acceptance.
5. Only after explicit approval, the owner signs each package and the repository database locally with the approved YubiKey-backed signing setup.
6. Publish the signed package set, database, signatures, and manifest as a Pages deployment artifact after separate explicit approval.

## Retention

Retain the newest three published releases for each public application, including matching packages, signatures, database state, and manifest. Retain lightweight provenance indefinitely: source and packaging revisions, artifact checksums, build environment identity, validation result, approval reference, and signer fingerprint.

## Open security design

Signing-key hierarchy, YubiKey configuration, recovery-material location, revocation procedure details, and key rollover remain owner-only decisions pending separate approval. SEC-017 applies: recovery material must be encrypted and access-controlled; no plaintext static secrets in Git, CI, documentation, or logs.

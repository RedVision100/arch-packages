# Red Vision Arch Packages

Source-only packaging repository and centralized GitHub Actions build infrastructure for Red Vision public Arch Linux packages, with an eventual public binary repository named `redvision`.

## Scope

- `ghostty` is public and initially targets `x86_64`.
- Encrypted Linux Backup can be added after its approved package recipe is ready.
- `Budget` remains private. This repository must not contain its source, artifacts, private release metadata, or public CI path until the owner approves a separate distribution design.
- Generated binary packages and repository databases never enter this repository's Git history. They will be deployed separately to GitHub Pages only after explicit owner approval.

## Current status

Local Ghostty compilation is closed after repeated verified host-memory exhaustion. The repository contains a manual-only GitHub Actions design for one unsigned Ghostty build from an exact packaging commit. No CI build has been dispatched. No package has been signed, installed, published, or configured on a client. GitHub Pages is not enabled.

## Repository precedence

Pacman resolves a package from the first configured repository that contains its name. It does not compare versions across later repositories. When separately approved, `redvision` must be configured before `omarchy` and `extra` to intentionally override official `ghostty` packages.

## Release trust model

- Builds use an approved clean Arch environment and retain nonsecret evidence.
- GitHub Actions emits unsigned artifacts and public evidence only. It must never receive a private OpenPGP key, YubiKey access, PIN, recovery material, or signing authority.
- The owner manually verifies intended artifacts, installation and rollback acceptance, then signs packages plus repository metadata locally with the approved YubiKey-backed key.
- Publication requires a separate explicit owner approval for the exact release manifest and artifact hashes.

Read `docs/` before implementing or releasing. The deferred [signing and distribution design](docs/signing-distribution-design.md) defines the required trust, recovery, retention, and approval gates.

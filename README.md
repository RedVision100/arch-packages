# Red Vision Arch Packages

Source-only packaging repository for Red Vision applications and an eventual public Arch Linux binary repository named `redvision`.

## Scope

- `ghostty` is public and initially targets `x86_64`.
- `Budget` remains private. This repository must not contain its source, artifacts, or private release metadata until the owner approves a separate distribution design.
- Generated binary packages and repository databases never enter this repository's Git history. They will be deployed separately to GitHub Pages only after explicit owner approval.

## Current status

The Ghostty recipe is prepared for owner review only. No package has been built, signed, published, installed, or configured on a client. GitHub Pages is not enabled.

## Repository precedence

Pacman resolves a package from the first configured repository that contains its name. It does not compare versions across later repositories. When separately approved, `redvision` must be configured before `omarchy` and `extra` to intentionally override official `ghostty` packages.

## Release trust model

- Builds use a clean Arch environment after separate approval of the required tooling.
- GitHub Actions may eventually build and emit public evidence only. It must never receive a private OpenPGP key, YubiKey access, PIN, recovery material, or signing authority.
- The owner manually verifies the intended release and signs packages plus repository metadata locally with the approved YubiKey-backed key.
- Publication requires a separate explicit owner approval for the exact release manifest and artifact hashes.

Read `docs/` before implementing or releasing.

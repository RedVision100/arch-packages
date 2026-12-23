# Versioning and upstream maintenance

## Ghostty versioning

The initial Red Vision build is `1.4.1.r6.g5245f09-1` for source commit `5245f09fd517d5d8b63f7a5604aed66de3b1dbfd`.

- `pkgver` identifies the upstream base version plus the pinned commit distance and abbreviated commit.
- `pkgrel` starts at `1` and increments only for packaging-only corrections. A source change resets it to `1`.
- Before release, confirm Pacman ordering against the currently supported Arch and Omarchy versions.
- This version is greater than 1.4.0 and 1.4.1, and lower than 1.4.2 under `vercmp`.

## Repository precedence

Pacman selects the first configured repository containing a package name; it does not compare package versions in later repositories. Once separately approved, client setup must place `[redvision]` before `[omarchy]` and `[extra]` to intentionally override official Ghostty packages. The repository must retain the official package names and split-package relationships.

## Monitoring policy

Before a Ghostty release, review:

1. Ghostty upstream security advisories, releases, and relevant commits.
2. Arch Linux's official Ghostty PKGBUILD, `.SRCINFO`, dependencies, patches, split packages, and build changes.
3. Omarchy's Ghostty package/repository metadata and integration expectations.
4. Arch security updates affecting direct runtime and build dependencies.

Create or update a tracked issue for material upstream, security, packaging, or Omarchy-compatibility changes. A security update should be triaged promptly; source or packaging changes require normal release approval and fresh validation. Do not silently track an upstream branch for a release.

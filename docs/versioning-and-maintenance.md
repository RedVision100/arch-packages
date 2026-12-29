# Versioning and maintenance

## Ghostty

The package recipe pins a specific commit from the [Red Vision Ghostty fork](https://github.com/RedVision100/ghostty). The current recipe uses version `1.4.1.r6.g5245f09-1`.

- `pkgver` identifies the source version and commit.
- `pkgrel` increments for packaging-only corrections and resets when the source version changes.
- Package version ordering is checked against supported Arch Linux and Omarchy packages before release.

## Repository precedence

Pacman selects the first configured repository containing a package name. It does not compare versions across later repositories. The planned Red Vision repository must be listed before competing repositories if users intentionally choose to install our Ghostty package in place of theirs.

## Updates

Upstream Ghostty releases and security fixes, Arch Linux packaging changes, dependency updates and Omarchy compatibility are reviewed before packaging updates. Changes are tracked in GitHub issues and validated before release. Source revisions remain pinned rather than following a moving upstream branch.

# Installing Red Vision packages

The public package repository is not yet available. No changes to `pacman.conf` or the system keyring are needed at this stage.

When distribution is ready, installation instructions will include how to:

- Verify the public signing key's fingerprint independently and establish trust.
- Add the `redvision` repository in the correct order. Pacman uses the first matching repository, so this matters when replacing a package supplied by Arch Linux or Omarchy.
- Require valid package and repository database signatures without bypassing signature checks.
- Remove the repository and restore the original packages if needed.

For Ghostty's optional clipboard action and upgrade behavior, see [Ghostty clipboard feature](ghostty-custom-fork.md).

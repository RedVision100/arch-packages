# Ghostty custom-fork feature guidance

The Ghostty packages prepared by this repository may be built from the Red
Vision Host fork rather than an official upstream Ghostty release. Fork-specific
behavior must be described separately from upstream behavior.

## Copy Last Command Output

The fork provides `copy_last_command_output`, which copies retained output from
the most recent shell command to the standard clipboard. It depends on OSC 133
shell-integration marks to identify command boundaries. It excludes the command
and following prompt, uses primary-screen scrollback only, and cannot recover
output that has already been discarded by the configured scrollback limit.

When no copyable output is retained, the accepted build preserves the existing
clipboard. Do not rely on a notification, SSH-session behavior, or shell support
outside the specific build and environment that have been tested.

The action is opt-in. Packages do not create or modify user configuration. A
user who wants the recommended shortcut can add this line to their own Ghostty
configuration:

```ini
keybind = ctrl+shift+y=copy_last_command_output
```

Users may choose another unused `keybind` value. The action is also listed as
**Copy Last Command Output** in the command palette where the installed build
supports that interface. On Linux, Ghostty's command palette requires
libadwaita 1.5 or later.

For the canonical fork-specific usage notes, including shell-integration and
restart requirements, see the companion Ghostty-fork document:

<https://github.com/RedVision100/ghostty/blob/main/docs/red-vision-copy-last-command-output.md>

## Upgrades

After replacing Ghostty packages, fully terminate an existing Ghostty GTK
single-instance process and start Ghostty again before accepting a new feature.
A process resolving to `/usr/bin/ghostty (deleted)` continues running the prior
binary; this lifecycle state is not a packaging defect.

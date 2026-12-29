# Ghostty clipboard feature

These packages use the [Red Vision Ghostty fork](https://github.com/RedVision100/ghostty), which adds an optional action for copying the output of the last shell command.

## Copy Last Command Output

The `copy_last_command_output` action copies retained output from the most recent command to the clipboard, excluding the command itself and the following prompt. It uses OSC 133 shell integration to identify command boundaries. It works with retained primary-screen scrollback and cannot recover output that has already been discarded.

If no copyable output remains, the existing clipboard is preserved. Shell and SSH behavior may vary with shell integration support; SSH-specific behavior has not been verified.

To enable the shortcut, add this line to your Ghostty configuration:

```ini
keybind = ctrl+shift+y=copy_last_command_output
```

You can choose any available shortcut instead. The action is also available as **Copy Last Command Output** in the command palette on supported builds. On Linux, the command palette requires libadwaita 1.5 or later. Packages do not make changes to your personal configuration.

For more information, see the [fork documentation](https://github.com/RedVision100/ghostty/blob/main/docs/red-vision-copy-last-command-output.md).

## Upgrades

After updating Ghostty, fully exit all existing Ghostty windows and terminate any remaining single-instance process before restarting it. Otherwise, the previous executable may remain loaded and newly added actions may not appear.

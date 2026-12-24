# Ghostty

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: terminal
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`terminal.ghostty` gives the Ghostty terminal the same appearance on every Mac: a
Catppuccin theme that follows the light or dark mode of the system, balanced
padding, and a steady block cursor outside the shell prompt. The font stays the
Ghostty default, JetBrains Mono, which the application includes.

## Dependencies and conflicts

The module is standalone. It has no dependencies, no declared conflicts, and no
exclusive group. It does not select a shell, a prompt, or tmux.

## Prerequisites and managed configuration

The schema-1 manifest declares the application `Ghostty.app`.
[ADR 0019](../../adr/0019-define-macos-application-presence.md) defines how the
check finds it. The module alone owns `home/dot_config/ghostty/config.ghostty`,
rendered as `.config/ghostty/config.ghostty`. The file was checked with Ghostty
1.4.0. Older versions can ignore this file name.

## Options

There are no module options. For settings on one machine, create
`~/.config/ghostty/local.ghostty`. Ghostty reads it after the managed file, so it
takes precedence:

~~~text
font-size = 16
~~~

Dotfiles never creates, reads, or deletes that file. A missing file is not an
error.

## Plan, apply, verification, and recovery

Apply replaces an existing `config.ghostty` and
[keeps a copy](../../cli/apply.md#copies-of-replaced-files) of the old file. Move
the settings that you want to keep to `local.ghostty` first. Ghostty also still reads the older
file name `~/.config/ghostty/config`, before the managed file. Move its settings
too, and then remove it.

~~~console
./bin/dotfiles prerequisite check --modules terminal.ghostty --platform macos
./bin/dotfiles plan --modules terminal.ghostty --platform macos
./bin/dotfiles apply --modules terminal.ghostty --platform macos
/Applications/Ghostty.app/Contents/MacOS/ghostty +validate-config
~~~

The last command prints nothing when the configuration is valid. Reload the
configuration in Ghostty to see the result. Deselecting the module leaves the
file in place.

Ghostty also reads
`~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` on macOS. If
a managed setting has no effect, look for the same setting there and in
`~/.config/ghostty/config`.

## Platform, security, and privacy notes

This release supports macOS. The configuration sets no command, environment
variable, or key binding, and contains no private data.

## Tests and known limitations

Resolution, the standalone target, a present and a missing application, an
existing file, and idempotency are covered with a placeholder application. Where
Ghostty is installed, the tests validate the file with it, and skip the case of a
missing application.

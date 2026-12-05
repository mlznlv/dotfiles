# Inspect a saved profile

[Command guide](../README.md) / Profiles / Inspect

Show a saved profile's requested modules and their fresh resolution.

Available · Read-only · Chezmoi required.

## Usage

~~~text
dotfiles profile inspect <name> [--platform macos|debian]
~~~

This reads [saved custom profiles](save.md). For curated catalog profiles, use
[profile show](show.md).

## Example

~~~console
$ ./bin/dotfiles profile inspect daily --platform debian
Saved profile: daily
Requested modules: shell.zsh,shell.zsh.autosuggestions,prompt.starship
Resolved modules for debian:
  shell.zsh
  shell.zsh.autosuggestions
  prompt.starship
~~~

The composition is resolved against the current catalog every time. The file
must use the exact canonical format. The command stops with a specific error
when it encounters an unsupported schema.

## Exit codes

- `0` — the profile was inspected.
- `2` — the syntax or name is invalid.
- `3` — the profile is missing, unsafe, invalid, changed while being read, or
  not a valid composition for the platform.
- `4` — a required component or safe read operation is unavailable.

To select the profile, run
[`config set --saved`](../config/set.md#select-a-saved-profile). Return to the
[command guide](../README.md).

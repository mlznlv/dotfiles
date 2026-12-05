# Save a custom profile

[Command guide](../README.md) / Profiles / Save

Save a named composition of requested modules for later inspection or
selection.

Available · Mutates only CLI-owned profile storage · Chezmoi required.

## Usage

~~~text
dotfiles profile save <name> [--profile <profile-id> | --modules <id,id>]
                             [--add <id,id>] [--platform macos|debian]
~~~

A name matches `[a-z0-9]+(-[a-z0-9]+)*` and is at most 64 bytes. The name comes
before the options. Without `--platform`, the command detects the platform.

## What is saved

- `--profile` saves the curated profile's requested modules, then additions. An
  addition that repeats a curated module keeps the first occurrence.
- `--modules` saves those modules, then additions. Repeats fail.
- With neither, the active selection is read and validated, and `--add` applies
  to this save only. A missing or invalid selection fails.

An explicit base never reads the active selection. Dependencies are not added
to the saved list. Saving never selects, renders, or applies anything.

~~~console
$ ./bin/dotfiles profile save daily --profile shell.minimal --platform debian
Saved profile created: daily
Local selection: unchanged.
Managed home configuration: unchanged.
~~~

The file is `dotfiles/profiles/daily.toml` below the configuration root used by
[config set](../config/set.md):

~~~toml
schema = 1

[profile]
modules = ["shell.zsh", "shell.zsh.autosuggestions", "prompt.starship"]
~~~

A file holds at most 16,384 bytes and 128 modules. Directories use mode `0700`
and files `0600`. An unsafe existing path causes the command to fail.

## Create-only behavior

A saved profile is never replaced. Saving identical contents again reports
`Saved profile unchanged: daily`. Choose a new name to save a different composition.

Writers use the directory lock `dotfiles/profiles.lock`. A second writer fails
immediately. Before removing a leftover lock, confirm that no writer is active.

## Exit codes

- `0` — the profile was created or was already identical.
- `2` — the syntax or name is invalid.
- `3` — the composition, platform, selection, or storage is invalid or unsafe,
  the name holds different contents, or the lock is held.
- `4` — a required component or filesystem operation failed, or publication
  could not be confirmed. Run [profile inspect](inspect.md) before relying on
  the profile.
- `129`, `130`, `143` — handled HUP, INT, or TERM. A signal after publication
  leaves the profile in place. If a later step also fails, the command exits `4`
  instead.

Next: [inspect the saved profile](inspect.md) or return to the
[command guide](../README.md).

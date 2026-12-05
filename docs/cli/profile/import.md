# Import a saved profile

[Command guide](../README.md) / Profiles / Import

Validate an exported profile from standard input and save it under a new name.

Available · Mutates only CLI-owned profile storage · Chezmoi required.

## Usage

~~~text
dotfiles profile import <name> [--platform macos|debian]
~~~

Pass the profile on standard input with a redirect or pipe.

~~~console
$ ./bin/dotfiles profile import daily-copy < "$HOME/daily.toml"
Saved profile created: daily-copy
Local selection: unchanged.
Managed home configuration: unchanged.
~~~

Names follow the [save rules](save.md). Without `--platform`, the command
detects the platform. A terminal on standard input is rejected.

## What is accepted

- At most 16,384 bytes in the exact canonical schema-1 format, with no NUL bytes.
- At most 128 modules that form a valid composition under the current catalog
  and platform.

The command reads until end of input, up to one byte past the limit. It holds
those bytes in a private mode-`0600` temporary file below `TMPDIR` (or `/tmp`),
outside the profile store, and validates that copy. It stores exactly the
validated bytes. Input is never executed, and diagnostics never repeat it.

The temporary file is removed on success, failure, and handled signals. HUP,
INT, or TERM sent to the command while it waits for input stops the read without
waiting for end of input. The command removes the temporary file, publishes
nothing, and exits `129`, `130`, or `143`. A signal that was already ignored when
the command started stays ignored.

## Create-only behavior

Import creates profiles under the same
[create-only rules and writer lock](save.md#create-only-behavior) as save.
Import changes only the profile store. To select the result, run
[`config set --saved`](../config/set.md#select-a-saved-profile).

## Exit codes

- `0` — the profile was created or was already identical.
- `2` — the syntax or name is invalid, or standard input is a terminal.
- `3` — the input, composition, platform, or storage is invalid or unsafe, the
  name holds different contents, or the lock is held.
- `4` — input could not be read or held privately, a required component or
  filesystem operation failed, or publication could not be confirmed. Run
  [profile inspect](inspect.md) before relying on the profile.
- `129`, `130`, `143` — handled HUP, INT, or TERM. A signal after publication
  leaves the profile in place. If a later step also fails, the command exits `4`
  instead.

Continue with [profile inspection](inspect.md) or return to the
[command guide](../README.md).

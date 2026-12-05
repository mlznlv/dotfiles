# Export a saved profile

[Command guide](../README.md) / Profiles / Export

Write a saved profile's exact file contents to standard output.

Available · Read-only · Chezmoi required.

## Usage

~~~text
dotfiles profile export <name> [--platform macos|debian]
~~~

The command verifies the [saved profile](save.md) against the current catalog
and platform, then writes its canonical bytes to standard output. Your shell
controls the destination.

~~~console
$ ./bin/dotfiles profile export daily > "$HOME/daily.toml"
~~~

The output holds a schema number and requested module identifiers. It holds no
profile name, platform, path, or machine or user identity. Your shell creates
the destination file, so its permissions follow your shell's settings.

Without `--platform`, the command detects the platform.

## Failures

A profile that fails validation produces no output. The shell may still create
or empty a redirected destination before the command runs. If writing fails,
discard whatever was written.

## Exit codes

- `0` — the profile was exported.
- `2` — the syntax or name is invalid.
- `3` — the profile is missing, unsafe, invalid, changed while being read, or
  not a valid composition for the platform, or the platform is unsupported.
- `4` — a required component or safe read operation is unavailable, or standard
  output could not be written.

A closed pipe can instead end the command with the `SIGPIPE` status.

Continue with [profile import](import.md) or return to the
[command guide](../README.md).

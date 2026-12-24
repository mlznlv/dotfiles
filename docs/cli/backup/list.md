# List copies of replaced files

[Command guide](../README.md) / Backup / List

Show the runs of copies that [apply](../apply.md#copies-of-replaced-files) kept
of the files it replaced.

Available · Read-only · Chezmoi not required.

## Usage

~~~text
dotfiles backup list
~~~

The command takes no options.

## Example

~~~console
$ ./bin/dotfiles backup list
Preserved copies in $HOME/.config/dotfiles/replaced, newest first:
  20260103T091500Z.Q7mK2p  2026-01-03 09:15:00 UTC  2 files, 3184 bytes
  20260102T030405Z.a1B2c3  2026-01-02 03:04:05 UTC  1 file, 912 bytes
~~~

With no copies, the command prints `No preserved copies.`

## What it returns

Each line is one apply run: its name, its UTC time from the name, the number of
files, and their total size in bytes. Runs are ordered by name, newest first.
Two runs from the same second are ordered by their random suffix.

The root is `$XDG_CONFIG_HOME` instead of `$HOME/.config` when that variable is
set. The command prints no file content and no absolute path. It creates,
changes, and deletes nothing.

An empty run, which a failed apply can leave, is listed with `0 files, 0 bytes`.

### Unexpected entries

Only real run directories with the expected name, owner, and modes are listed:
a `0700` directory that you own, containing only `0700` directories and `0600`
regular files that you own. Anything else in `replaced`, such as a symbolic
link, a file, a renamed directory, or a run with changed modes, is counted:

~~~text
Unexpected entries not touched: 1
~~~

The names are not printed, because they can contain control characters. Use
`ls -la` on the directory to inspect them. [backup prune](prune.md) never
deletes them.

## Common failures

`error: unsafe storage for replaced-file copies under $HOME/.config/dotfiles`
means that the root, `dotfiles`, or `replaced` is a symbolic link, is owned by
someone else, or that `dotfiles` or `replaced` does not have mode `0700`. Repair
the directory and rerun.

## Exit codes

- `0` — the runs were listed, including when there are none.
- `2` — an argument was supplied.
- `3` — the storage directories are unsafe.
- `4` — a required component or tool is unavailable, or the directory could not
  be read.

Next: [delete old runs](prune.md), or read
[ADR 0023](../../adr/0023-list-and-prune-preserved-copies.md) for the contract.
Return to the [command guide](../README.md).

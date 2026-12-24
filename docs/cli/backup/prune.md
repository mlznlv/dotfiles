# Delete old copies of replaced files

[Command guide](../README.md) / Backup / Prune

Keep the newest runs of copies that apply made and delete the older ones.

Available · Mutating and irreversible · Chezmoi not required.

## Usage

~~~text
dotfiles backup prune --keep <n> [--yes]
~~~

## Options

| Option | Meaning |
| --- | --- |
| `--keep <n>` | Required. The number of newest runs to keep: `0`, or a whole number of at most nine digits without a sign or leading zero. `0` deletes every run. |
| `--yes` | Delete without asking. Required when standard input is not a terminal. |

## Example

~~~console
$ ./bin/dotfiles backup prune --keep 1
Prune $HOME/.config/dotfiles/replaced: keep the newest 1 of 3 runs.
Runs to delete, oldest first:
  20260101T120000Z.x9Y8z7  2026-01-01 12:00:00 UTC  1 file, 912 bytes
  20260102T030405Z.a1B2c3  2026-01-02 03:04:05 UTC  1 file, 912 bytes

Delete these runs? Type yes to continue:
yes
Deleted: 20260101T120000Z.x9Y8z7
Deleted: 20260102T030405Z.a1B2c3
Pruned: 2 runs deleted, 1 kept.
~~~

## What it does

The command finds the runs that [backup list](list.md) shows, orders them by
name, and keeps the newest `<n>`. It shows the runs that it will delete and asks
for exactly `yes`. Any other answer, or end of input, prints
`Cancelled. Nothing was deleted.` When there are no more than `<n>` runs, it
prints `Nothing to delete` and does not ask.

Runs are deleted oldest first. Just before each one, the command checks the run
and its directories again, and prints `Deleted: <name>` once it is gone.

It deletes only run directories directly below `dotfiles/replaced`. It never
deletes the `replaced` directory itself, an unexpected entry, a managed file,
the saved selection, or a saved profile. Unexpected entries are counted, as in
[backup list](list.md#unexpected-entries), and left alone. Two runs from the
same second are ordered by their random suffix, so `--keep` may keep the one
that ran first.

No other command deletes copies. Apply never prunes.

## Common failures

- **A run changed during deletion.** If a run no longer passes the check, the
  command stops, lists the remaining runs as `Not deleted: <name>`, and exits 3.
  Inspect the directory and rerun.
- **A run could not be removed.** The command prints `Partly deleted: <name>`
  and lists the remaining runs as `Not deleted`. Check the permissions of that
  run, then rerun or remove it by hand.
- **Interrupted.** The command prints the same record, then exits with the
  signal status.
- **Unsafe storage.** See [backup list](list.md#common-failures).

## Exit codes

- `0` — the runs were deleted, nothing was to be deleted, or you cancelled.
- `2` — the syntax or the `--keep` value is invalid, and nothing is read; or `--yes` is missing
  without a terminal, after the plan is printed. Nothing is deleted.
- `3` — the storage directories are unsafe, or a run changed before deletion.
- `4` — a required component or tool is unavailable, the directory could not
  be read, or a run could not be fully removed.
- `129`, `130`, `143` — interrupted by HUP, INT, or TERM.

Deleted copies cannot be restored. See
[ADR 0023](../../adr/0023-list-and-prune-preserved-copies.md) for the contract,
or return to the [command guide](../README.md).

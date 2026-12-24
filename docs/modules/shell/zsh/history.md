# Zsh history

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: shell
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`shell.zsh.history` gives interactive Zsh a large history that all open shells
share. A repeated command is kept once, and a command that starts with a space is
not saved.

This module follows [ADR 0018](../../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`. It has no declared conflicts and no exclusive
group.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zsh` command. The module alone owns
`home/dot_config/zsh/history.zsh`, rendered as `.config/zsh/history.zsh`. When the
module is selected, the Zsh-owned template sources that fixed path.

The file sets `~/.zsh_history` as the history file, keeps 100,000 entries in
memory and on disk, and enables `EXTENDED_HISTORY`, `SHARE_HISTORY`,
`HIST_IGNORE_ALL_DUPS`, `HIST_SAVE_NO_DUPS`, and `HIST_IGNORE_SPACE`. Each entry
has a timestamp, which sharing needs.

## Options

There are no module options. To change a setting on one machine, select
[`shell.zsh.local`](local.md) and set it in your own file, which Zsh reads later.

## Plan, apply, verification, and recovery

Apply replaces an existing `~/.config/zsh/history.zsh` and
[keeps a copy](../../../cli/apply.md#copies-of-replaced-files) of the old file.

Copy `~/.zsh_history` first if it has more than 100,000 entries. Zsh keeps only
the newest 100,000 when it saves the file.

~~~console
./bin/dotfiles resolve --modules shell.zsh.history --platform macos
./bin/dotfiles plan --modules shell.zsh.history --platform macos
./bin/dotfiles apply --modules shell.zsh.history --platform macos
~~~

The plan lists `.config/zsh/history.zsh` and `.zshrc`. To verify, open a new
terminal and run `print $HISTSIZE $SAVEHIST`, which prints `100000 100000`.

Deselecting the module removes its line from `.zshrc` on the next apply and
leaves the file in place. If an apply fails, correct the reported target and run
it again.

## Platform, security, and privacy notes

This release supports macOS. Commands can contain sensitive arguments. At
each start, the module limits the history file to its owner with mode `0600`. It
creates an empty file when none exists. It leaves a file alone that is not a
regular file or that belongs to another user. When Zsh saves the history, it
drops older copies of a command and the oldest entries above the limit. A leading space keeps one command out of the history, but it does not
replace proper secret handling. Dotfiles never reads the history file.

## Tests and known limitations

Resolution, the exact activation and its position, plan targets, and idempotency
are covered. Where Zsh is installed, the tests also start it and check the
resulting settings. The history path is fixed. A
different `HISTFILE` from an earlier startup file is replaced.

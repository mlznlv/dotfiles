# Zsh completion

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: shell
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`shell.zsh.completion` starts the native Zsh completion system with a selection
menu and case-insensitive matching. It also fixes the editing keys, so that they
behave the same in every terminal.

This module follows [ADR 0018](../../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`. It has no declared conflicts and no exclusive
group.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zsh` command. The module alone owns
`home/dot_config/zsh/completion.zsh`, rendered as `.config/zsh/completion.zsh`. When the
module is selected, the Zsh-owned template sources that fixed path.

The file runs `compinit` with one cache file for each Zsh version below
`${XDG_CACHE_HOME:-~/.cache}/zsh`. It selects Emacs key bindings, completes with
Tab, goes back with Shift-Tab, and walks through history with the arrow keys.

Completion functions of other tools come from `fpath`. The module adds no
folders to it. Your login environment or `~/.zprofile` must add them before
`.zshrc` runs.

## Options

There are no module options. To change a setting on one machine, select
[`shell.zsh.local`](local.md) and set it in your own file, which Zsh reads later.

## Plan, apply, verification, and recovery

Apply replaces an existing `~/.config/zsh/completion.zsh` and
[keeps a copy](../../../cli/apply.md#copies-of-replaced-files) of the old file.

~~~console
./bin/dotfiles resolve --modules shell.zsh.completion --platform macos
./bin/dotfiles plan --modules shell.zsh.completion --platform macos
./bin/dotfiles apply --modules shell.zsh.completion --platform macos
~~~

The plan lists `.config/zsh/completion.zsh` and `.zshrc`. To verify, open a new
terminal and run `bindkey '^[[Z'`, which prints `reverse-menu-complete`.

Deselecting the module removes its line from `.zshrc` on the next apply and
leaves the file in place. If an apply fails, correct the reported target and run
it again.

## Platform, security, and privacy notes

This release supports macOS. A new cache folder is private to you, because Zsh
runs the cache as code. The module does not change an existing folder. `compinit`
keeps its security check: if a
completion folder is writable by other users, Zsh asks before it loads functions
from it. Correct the folder permissions that `compaudit` lists.

## Tests and known limitations

Resolution, the exact activation and its position, plan targets, and idempotency
are covered. Where Zsh is installed, the tests also start it and check the
resulting settings. The selection of Emacs key bindings
replaces a Vi mode that an earlier startup file selected.

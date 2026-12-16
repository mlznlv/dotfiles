# fzf

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: cli
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`cli.fzf` adds fuzzy search to interactive Zsh:

| Keys | Result |
| --- | --- |
| Ctrl-R | Search the command history |
| Ctrl-T | Insert a file path |
| Alt-C | Change to a folder |
| `**` and Tab | Fuzzy completion |

This module follows [ADR 0018](../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`, because its complete effect is a Zsh
activation. It has no declared conflicts and no exclusive group.

## Prerequisites and managed configuration

The schema-1 manifest declares the `fzf` command. Version 0.48.0
or newer is required, because older versions do not have the `--zsh` option. The
prerequisite check does not read the version. The module owns no rendered target. When it is selected, the
Zsh-owned template adds this line:

~~~zsh
source <(fzf --zsh)
~~~

The line comes after `shell.zsh.completion`, so fzf keeps normal completion for
Tab without `**`.

The command must be on `PATH` before `.zshrc` runs. Add its folder in your
`~/.zprofile`, because apply replaces `.zshrc` and the `PATH` lines in it.

## Options

There are no module options. Export environment variables such as
`FZF_DEFAULT_OPTS` in your `~/.zprofile`. fzf reads some variables, for example
`FZF_CTRL_T_COMMAND`, while it loads, so the file of
[`shell.zsh.local`](../shell/zsh/local.md) is too late for them.

## Plan, apply, verification, and recovery

~~~console
./bin/dotfiles prerequisite check --modules cli.fzf --platform macos
./bin/dotfiles plan --modules cli.fzf --platform macos
./bin/dotfiles apply --modules cli.fzf --platform macos
~~~

The plan shows only `.zshrc`. To verify, open a new
terminal and run `bindkey '^R'`, which prints `fzf-history-widget`.

Deselecting the module removes the line on the next apply. If you uninstall
fzf, deselect the module too. Otherwise each new shell reports that the command
is missing, and continues.

## Platform, security, and privacy notes

This release supports macOS. fzf reads the command
history and file names on your machine and sends nothing. Each shell start runs the `fzf` command and
evaluates the Zsh code that it prints, so the installed command has the same
trust as your startup files.

## Tests and known limitations

Resolution, the exact activation and its position, plan targets, a missing
command, and idempotency are covered without running fzf. The pull request that
added the module records a check with a real version.

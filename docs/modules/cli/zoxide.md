# zoxide

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: cli
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`cli.zoxide` adds the `z` command, which jumps to a folder that you visited
before by a part of its name. `zi` selects the folder interactively and needs
fzf.

This module follows [ADR 0018](../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`, because its complete effect is a Zsh
activation. It has no declared conflicts and no exclusive group.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zoxide` command. The
prerequisite check does not read the version. The module owns no rendered target. When it is selected, the
Zsh-owned template adds this line:

~~~zsh
eval "$(zoxide init zsh)"
~~~

The line comes after `shell.zsh.completion`, because zoxide registers its
completions only when the completion system is active.

The command must be on `PATH` before `.zshrc` runs. Add its folder in your
`~/.zprofile`, because apply replaces `.zshrc` and the `PATH` lines in it.

## Options

There are no module options. Export environment variables
such as `_ZO_EXCLUDE_DIRS` in your `~/.zprofile`.

## Plan, apply, verification, and recovery

~~~console
./bin/dotfiles prerequisite check --modules cli.zoxide --platform macos
./bin/dotfiles plan --modules cli.zoxide --platform macos
./bin/dotfiles apply --modules cli.zoxide --platform macos
~~~

The plan shows only `.zshrc`. To verify, open a new
terminal and run `whence -w z`, which prints `z: function`.

Deselecting the module removes the line on the next apply. If you uninstall
zoxide, deselect the module too. Otherwise each new shell reports that the command
is missing, and continues.

## Platform, security, and privacy notes

This release supports macOS. zoxide stores the paths of
visited folders in its own database on your machine. Dotfiles never reads it. Each shell start runs the `zoxide` command and
evaluates the Zsh code that it prints, so the installed command has the same
trust as your startup files.

## Tests and known limitations

Resolution, the exact activation and its position, plan targets, a missing
command, and idempotency are covered without running zoxide. The pull request that
added the module records a check with a real version.

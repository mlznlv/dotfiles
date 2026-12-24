# Zsh aliases

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: shell
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`shell.zsh.aliases` defines short commands for listing files, restarting the
shell, and everyday Git work.

This module follows [ADR 0018](../../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`. It has no declared conflicts and no exclusive
group.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zsh` command. The module alone owns
`home/dot_config/zsh/aliases.zsh`, rendered as `.config/zsh/aliases.zsh`. When the
module is selected, the Zsh-owned template sources that fixed path.

| Alias | Command |
| --- | --- |
| `ll` | `ls -lah` |
| `reload` | `exec zsh -l` |
| `g`, `gst`, `gss` | `git`, `git status`, `git status --short --branch` |
| `ga`, `gaa` | `git add`, `git add --all` |
| `gb`, `gco`, `gsw`, `gswc` | `git branch`, `git checkout`, `git switch`, `git switch -c` |
| `gc`, `gca` | `git commit`, `git commit --amend` |
| `gd`, `gds` | `git diff`, `git diff --staged` |
| `gf`, `gl`, `gp` | `git fetch --all --prune`, `git pull`, `git push` |
| `gcl`, `gr` | `git clone`, `git restore` |
| `glog` | `git log --graph --decorate --oneline --all` |

These are shell aliases. Aliases inside Git configuration stay with the user, as
[ADR 0015](../../../adr/0015-define-macos-workstation-profiles.md) defines. The
module does not require Git: without it, only the Git aliases fail when you use
them.

## Options

There are no module options. To change an alias on one machine, select
[`shell.zsh.local`](local.md) and define it again in your own file, which Zsh reads
later. Before you define a function with the name of an alias, remove the alias on
a separate line. Otherwise Zsh reports an error and ignores the rest of the file:

~~~zsh
unalias gco
gco() { git checkout "$@"; }
~~~

## Plan, apply, verification, and recovery

Apply replaces an existing `~/.config/zsh/aliases.zsh` and
[keeps a copy](../../../cli/apply.md#copies-of-replaced-files) of the old file.

~~~console
./bin/dotfiles resolve --modules shell.zsh.aliases --platform macos
./bin/dotfiles plan --modules shell.zsh.aliases --platform macos
./bin/dotfiles apply --modules shell.zsh.aliases --platform macos
~~~

The plan lists `.config/zsh/aliases.zsh` and `.zshrc`. To verify, open a new
terminal and run `whence -w ll glog`.

Deselecting the module removes its line from `.zshrc` on the next apply and
leaves the file in place. If an apply fails, correct the reported target and run
it again.

## Platform, security, and privacy notes

This release supports macOS. The file contains no private paths, host names,
or work-specific commands. Keep those in your own file.

## Tests and known limitations

Resolution, the exact activation and its position, plan targets, and idempotency
are covered. Where Zsh is installed, the tests also start it and check the
resulting settings. An alias hides a command with the
same name in interactive shells. Run `command <name>` to reach that command.

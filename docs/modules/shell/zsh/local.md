# Zsh local include

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: shell
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`shell.zsh.local` lets the managed `.zshrc` source one file that you own:
`~/.config/zsh/local.zsh`. Use it for private aliases, paths, and settings that
no module covers. After apply, every new interactive Zsh reads the file if it
exists.

This module follows [ADR 0017](../../../adr/0017-allow-one-user-owned-zsh-include.md).

## Dependencies and conflicts

The module depends on `shell.zsh`. It has no declared conflicts and no exclusive
group. No curated profile requests it.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zsh` command. The module owns no rendered
target. When it is selected, the Zsh-owned template adds this activation after
Starship:

~~~zsh
if [[ -f "$HOME/.config/zsh/local.zsh" && -r "$HOME/.config/zsh/local.zsh" ]]; then
  source -- "$HOME/.config/zsh/local.zsh"
fi
~~~

Dotfiles never creates, reads, checks, reports, or deletes the file.

## Options

There are no module options. The path is fixed.

## Plan, apply, verification, and recovery

~~~console
./bin/dotfiles resolve --modules shell.zsh.local --platform macos
./bin/dotfiles plan --modules shell.zsh.local --platform macos
./bin/dotfiles apply --modules shell.zsh.local --platform macos
~~~

The plan shows only `.zshrc`. To check the result, add `alias local-check='true'`
to the file, open a new terminal, and run `whence -w local-check`.

A missing file is not an error. The file runs after completion and the tool
activations. `fpath` entries, and variables that a tool reads while it loads,
belong in an earlier startup file such as `~/.zprofile`. If a mistake in the file breaks startup, run
`zsh -f` to get a shell that reads no startup files, and correct the file.
Deselecting the module removes the activation on the next apply and leaves the
file in place.

## Move an existing configuration

Apply replaces the complete `.zshrc` and
[keeps a copy](../../../cli/apply.md#copies-of-replaced-files) of the old file.
Before the first apply, move the settings that you want to keep to
`~/.config/zsh/local.zsh`. Remove them from that file when a module covers them.

## Platform, security, and privacy notes

This release supports macOS. The file runs with your permissions, like any other
Zsh startup file. Keep secrets out of it, and do not commit it to a public
repository.

## Tests and known limitations

Resolution, the exact activation, its position, unchanged output of existing
compositions, plan targets, and idempotency are covered. Where Zsh is installed,
the tests also start it with a present and a missing file. Dotfiles does not
check the syntax of the file.

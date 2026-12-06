# Git

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: vcs
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`vcs.git` sets the default branch for new repositories to `main`. Apply writes
`~/.config/git/dotfiles-baseline.inc`. The setting takes effect after you or
your provisioning system add the include. [Activation](#activation)

This module follows [ADR 0015](../../adr/0015-define-macos-workstation-profiles.md).

## Dependencies and conflicts

The module is standalone. It has no dependencies, no declared conflicts, and no
exclusive group. The [`development.workstation`](../../profiles/development/workstation.md)
profile requests it, and you can select it alone or add it to another
composition.

## Prerequisites and managed configuration

The schema-1 manifest declares the `git` command on macOS. `prerequisite check`
locates an external executable file through absolute PATH entries without
invoking it. If Git is missing, `plan` and `apply` stop with status 5 before
any change.

This module alone declares `home/dot_config/git/dotfiles-baseline.inc`, which
normalizes to `.config/git/dotfiles-baseline.inc`. The file contains only this
setting:

~~~gitconfig
[init]
    defaultBranch = main
~~~

Git 2.28 or newer supports the setting.

## Options

There are no module options or local defaults.

## Activation

Add this entry once to a Git configuration file that you own:

~~~gitconfig
[include]
    path = ~/.config/git/dotfiles-baseline.inc
~~~

Git loads the included file in place. A setting written below the include, and a
setting in a repository, can take precedence over the fragment. The fragment is
located relative to your home directory even when Git reads its user
configuration from an alternate `XDG_CONFIG_HOME` directory.

To see which file supplies the value, run:

~~~console
git config --includes --show-origin --get init.defaultBranch
~~~

You or your provisioning system own Git installation, global Git files, and
settings such as identity, signing, credentials, aliases, and private includes.

## Plan, apply, verification, and recovery

Inspect metadata, preview only the Git-owned target, then explicitly apply the
same selection:

~~~console
./bin/dotfiles module show vcs.git
./bin/dotfiles resolve --modules vcs.git --platform macos
./bin/dotfiles prerequisite check --modules vcs.git --platform macos
./bin/dotfiles plan --modules vcs.git --platform macos
./bin/dotfiles apply --modules vcs.git --platform macos
~~~

The plan reports create or update for `.config/git/dotfiles-baseline.inc`, or
`No changes.` Apply confirms, recomputes, and verifies that target. If it fails,
correct the reported problem and rerun. Completed changes stay in place.

Deselecting the module leaves the fragment in place. To stop using the setting,
remove its include from your Git configuration.

## Platform, security, and privacy notes

This release supports macOS. Qualify any additional platform separately.
Discovery, planning, and apply check Git's presence by inspecting executable
metadata. Apply writes the fragment with the current user's permissions.

## Tests and known limitations

Schema, ownership, discovery, macOS and Debian availability, exact resolution,
missing-Git failure, exact plan targets, isolated apply, and idempotency are
covered. A fixture with real Git and an alternate XDG directory checks the
include origin, `git init` using `main`, a later override, and that your Git
files are byte-for-byte unchanged by apply. The tests record the Git and
Chezmoi versions they use.

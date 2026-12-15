# Development workstation

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Intended targets: macOS developer machines
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Intent and expected result

`development.workstation` combines the shared interactive Zsh baseline from
[`personal.workstation`](../personal/workstation.md) with a Git baseline for new
repositories. It adds no editor, terminal, or runtime configuration. The
composition can be previewed and explicitly applied without installing any of
its prerequisite software.

This profile follows [ADR 0015](../../adr/0015-define-macos-workstation-profiles.md).

## Requested modules

- [`shell.zsh`](../../modules/shell/zsh/zsh.md) provides the primary
  interactive shell.
- [`shell.zsh.autosuggestions`](../../modules/shell/zsh/autosuggestions.md)
  provides command suggestions.
- [`vcs.git`](../../modules/vcs/git.md) provides the Git baseline fragment.

## Resolved dependencies

Autosuggestions depends on `shell.zsh`, which the profile already requests. Git
has no dependencies. The deterministic result is:

~~~text
shell.zsh
shell.zsh.autosuggestions
vcs.git
~~~

## Optional additions and conflicts

Add any released macOS-compatible module that does not conflict or share an
exclusive group, such as `prompt.starship`.

## Selection and planning

~~~console
./bin/dotfiles profile show development.workstation
./bin/dotfiles resolve --profile development.workstation --platform macos
./bin/dotfiles prerequisite check --profile development.workstation --platform macos
./bin/dotfiles plan --profile development.workstation --platform macos
./bin/dotfiles apply --profile development.workstation --platform macos
~~~

The plan covers exactly `.config/git/dotfiles-baseline.inc`,
`.config/zsh/autosuggestions.zsh`, and `.zshrc`, or reports `No changes.` A
missing `git` command fails the prerequisite check before any plan or change.

## Managed targets and apply behavior

The profile manages the existing Zsh target. After you confirm, apply replaces an
existing `.zshrc` with the freshly rendered file, so review the plan first. When
you move from [`shell.minimal`](../shell/minimal.md), add `prompt.starship`
explicitly to keep Starship activation. Files from modules you no longer select
stay in place, as with every other apply.

Git activation takes one explicit step that Dotfiles never performs. Add this
entry once to a Git configuration file that you own:

~~~gitconfig
[include]
    path = ~/.config/git/dotfiles-baseline.inc
~~~

Git loads the include in place, so settings below it and repository settings can
take precedence. The path is relative to your home directory even with an
alternate XDG directory. The profile never changes global Git files, identity,
signing, or credentials. See the [Git module](../../modules/vcs/git.md) for
verification and retention.

## Security, privacy, and connectivity

Released commands invoke no provider, prerequisite, network access, or privilege
escalation. Presence checks inspect executable and artifact metadata only and
never install the named tools, including Git.

## Verification and recovery

Run `catalog validate`, `profile show`, `resolve`, `prerequisite check`, and
`plan`. If apply stops, correct the reported failure and rerun; completed files
remain and converged targets disappear from the next plan. No rollback or
removal exists.

## Tests and known limitations

Exact profile data, resolution, macOS and Debian availability, missing-Git
failure with zero mutation, exact plan targets, isolated apply, idempotency, and
a real Git include with an alternate XDG directory are covered. Debian-family
Linux is not supported by this profile. The profile does not request the released
terminal, editor, runtime, and command-line modules. Add them explicitly.

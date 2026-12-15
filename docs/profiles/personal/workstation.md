# Personal workstation

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Intended targets: macOS machines used interactively with Zsh
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Intent and expected result

`personal.workstation` describes interactive Zsh with command suggestions on
macOS. It adds no Git, prompt, terminal, editor, or runtime configuration. The
composition can be previewed and explicitly applied without installing any of
its prerequisite software.

This profile follows [ADR 0015](../../adr/0015-define-macos-workstation-profiles.md).

## Requested modules

- [`shell.zsh`](../../modules/shell/zsh/zsh.md) provides the primary
  interactive shell.
- [`shell.zsh.autosuggestions`](../../modules/shell/zsh/autosuggestions.md)
  provides command suggestions.

## Resolved dependencies

Autosuggestions depends on `shell.zsh`, which the profile already requests. The
deterministic result is:

~~~text
shell.zsh
shell.zsh.autosuggestions
~~~

## Optional additions and conflicts

Add any released macOS-compatible module that does not conflict or share an
exclusive group, such as [`vcs.git`](../../modules/vcs/git.md) or
`prompt.starship`. [`development.workstation`](../development/workstation.md)
requests every released macOS module except `shell.zsh.local`.

## Selection and planning

~~~console
./bin/dotfiles profile show personal.workstation
./bin/dotfiles resolve --profile personal.workstation --platform macos
./bin/dotfiles prerequisite check --profile personal.workstation --platform macos
./bin/dotfiles plan --profile personal.workstation --platform macos
./bin/dotfiles apply --profile personal.workstation --platform macos
~~~

The plan covers exactly `.config/zsh/autosuggestions.zsh` and `.zshrc`, or
reports `No changes.`

## Managed targets and apply behavior

The profile manages the existing Zsh target. After you confirm, apply replaces an
existing `.zshrc` with the freshly rendered file, so review the plan first. When
you move from [`shell.minimal`](../shell/minimal.md), add `prompt.starship`
explicitly to keep Starship activation. Files from modules you no longer select
stay in place, as with every other apply.

## Security, privacy, and connectivity

Released commands invoke no provider, prerequisite, network access, or privilege
escalation. Presence checks inspect executable and artifact metadata only and
never install the named tools.

## Verification and recovery

Run `catalog validate`, `profile show`, `resolve`, `prerequisite check`, and
`plan`. If apply stops, correct the reported failure and rerun; completed files
remain and converged targets disappear from the next plan. No rollback or
removal exists.

## Tests and known limitations

Exact profile data, resolution, macOS and Debian availability, exact plan
targets, isolated apply, and idempotency are covered. Debian-family Linux is not
supported by this profile.

# ADR 0017: Allow one user-owned Zsh include

- Status: Accepted
- Date: 2026-12-15
- Supersedes: ADR 0010 (one added activation only)
- Superseded by: None

## Context

`shell.zsh` is the sole owner of `.zshrc`, and apply replaces the complete file.
A machine can have Zsh settings that do not belong in a public repository, such
as private aliases and paths. It can also have settings that no module covers
yet. Today the user must choose between those settings and the managed file.

[ADR 0010](0010-define-selection-aware-shell-rendering.md) lists every
activation line and forbids directory scanning. A user-owned file therefore
needs an explicit decision.

## Decision

Add one optional module, `shell.zsh.local`.

- It depends on `shell.zsh` and declares the `zsh` command as its only
  prerequisite. It owns no rendered target.
- When it is selected, the Zsh-owned template emits exactly these lines:

~~~zsh
if [[ -f "$HOME/.config/zsh/local.zsh" && -r "$HOME/.config/zsh/local.zsh" ]]; then
  source -- "$HOME/.config/zsh/local.zsh"
fi
~~~

- A missing file is not an error, and it leaves no failed exit status for the
  first prompt. A folder or a named pipe at this path is ignored.
- The first release supports `macos`. Debian needs its own qualification.
- The path is fixed. There is no option, glob, directory, or second file.
- Selecting the module is the consent to source the file. No curated profile
  requests it. A saved profile or an explicit selection can.
- The activation comes after Starship activation. [ADR 0018](0018-extend-the-zsh-activation-order.md)
  defines its place among later modules.

The user owns the file and its content. Dotfiles never creates, reads, parses,
checks, reports, or deletes it. Its path is the same on every machine and names
no user, so the module identifier in an exported profile reveals nothing about
the content.

## Consequences

- A machine can adopt the managed `.zshrc` and keep its private settings.
- Settings can move from the local file to modules one at a time.
- Existing compositions render the same bytes, because the activation needs an
  explicit selection.
- The local file runs with the same trust as any user startup file. A mistake in
  it can break shell startup, and Dotfiles cannot detect that.
- The file runs after completion and the tool activations. `fpath` entries, and
  variables that a tool reads while it loads, have no effect there. They belong
  in an earlier startup file such as `.zprofile`.
- The local file can repeat or override a managed setting. The user resolves
  such overlaps.

## Alternatives considered

- **Emit the activation for every `shell.zsh` selection:** simpler, but changes every
  existing composition and sources a file without explicit selection.
- **Source a directory of fragments:** flexible, but activates stale and unknown
  files. ADR 0010 already rejects it.
- **Manage the file content:** would move private data toward a public
  repository.
- **Leave it to `.zshenv` or `.zprofile`:** needs no change, but those files run
  before `.zshrc` and for other kinds of shells, so they cannot override or
  extend interactive settings.
- **Leave it to `.zlogin`:** runs after `.zshrc`, but only in login shells.

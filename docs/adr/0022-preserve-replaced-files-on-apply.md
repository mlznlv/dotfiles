# ADR 0022: Preserve replaced files on apply

- Status: Proposed
- Date: 2026-12-24
- Supersedes: None
- Superseded by: None

## Context

`dotfiles plan` names each target that apply will `create` or `update`, and by
design prints no destination content. `dotfiles apply` replaces every `update`
target and keeps no copy. A user with an existing shell, editor, or terminal
configuration can therefore lose local content without seeing it first. The only
protection is a manual copy that the user has to know about.

[ADR 0006](0006-define-phase-3-execution-contract.md) defines the plan and apply
contract: stop at the first failure, no rollback, and no cleanup.
[ADR 0011](0011-define-local-configuration-workflow.md) defines the CLI-owned
state directory and its safety rules. This decision adds to both and reverses
neither.

## Decision

Before apply replaces a target that the confirmed plan reports as `update`, it
keeps a copy of the exact current bytes. A `create`, unchanged, or unselected
target has no copy. Only the bytes are kept, not the original file mode.

### Location and naming

Each apply run that replaces files creates one directory below the state
directory from ADR 0011:

~~~text
$XDG_CONFIG_HOME/dotfiles/replaced/<UTC timestamp>.<random suffix>/<target>
~~~

When `XDG_CONFIG_HOME` is unset or empty, the root is `$HOME/.config`. The
timestamp has the form `YYYYMMDDTHHMMSSZ`, and `<target>` is the home-relative
target path, for example `.config/starship.toml`.

### Timing and failure

Apply makes all copies after confirmation and before the first replacement, and
compares each copy with the snapshot that it checks again immediately before the
write. If the state directory is unsafe, or a copy fails or differs, apply
replaces nothing, prints one error, and exits with status `4`. If apply fails
later, copies of targets that it did not reach remain.

A run with no `update` target does not access the state directory for
preservation.

### Privacy

The `replaced` directory and everything below it are user-only: directories use
mode `0700` and files `0600`. An existing `replaced` directory must be a real
directory with mode `0700` that the user owns. Apply reports the number of copies
and their location below the abbreviated root, `$XDG_CONFIG_HOME` or
`$HOME/.config`. It never prints their content. Copies are never part of a
profile export.

### Retention

Nothing deletes copies automatically, including an incomplete directory from a
failed or interrupted run. The user removes old run directories by hand. There
is no restore command; recovery is a manual copy back.

### Limits

- Another process can edit a target between the last comparison and the write by
  Chezmoi. That edit can be replaced without a copy.
- Apply does not flush copies to disk, so a power failure can lose them.

## Consequences

- The user can recover the content that apply replaced without preparing for it.
- A failed preservation never leaves a partly applied configuration.
- Apply is stricter. An update now fails when the state directory is unsafe, for
  example when `~/.config` is a symbolic link, even if only `.zshrc` changes.
- Old files can contain secrets, and copies accumulate. User-only modes and the
  removal instructions in the user guide limit this.
- The run directory name differs on every run. This is an exception to the rule
  that identical inputs produce identical output. Plan output does not change.

## Alternatives considered

- **Document a manual copy only.** Easy to miss, and different on each machine.
- **Print differences in the plan.** Existing files can contain private content,
  and plan output must not show destination content.
- **Copy each target immediately before its replacement.** It keeps no copy of an
  unreached target, but a failed copy could follow a completed replacement.
- **Delete old copies automatically.** It could remove the only copy of a user's
  file. A command that lists and removes copies needs its own decision.
- **Keep the home directory in Git.** Outside the product boundary.

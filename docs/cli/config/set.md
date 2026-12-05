# Save a local selection

[Command guide](../README.md) / Config set

Validate a profile or explicit module composition and save that exact intent
as the local active selection.

Available · Mutates only CLI-owned local state · Chezmoi required for catalog
validation.

## Usage

~~~text
dotfiles config set (--profile <profile-id> | --modules <id,id>)
                    [--add <id,id>] [--platform macos|debian]
dotfiles config set --saved <name> [--platform macos|debian]
~~~

Exactly one of `--profile`, `--modules`, and `--saved` is required. `--add`
preserves its requested order and cannot accompany `--saved`. Without `--platform`, the command detects macOS or a supported
Debian-family Linux system.

There is no prompt, approval flag, destination override, repair, reset, or
apply option.

## Select a saved profile

`--saved` validates a [saved profile](../profile/save.md), then copies its
module list into the active selection as `modules` with no additions:

~~~console
./bin/dotfiles config set --saved daily
~~~

The selection keeps no reference to the saved profile, so later changes to
either do not affect the other. A missing, unsafe, or invalid saved profile
exits `3` and leaves the selection unchanged. The summary, locking,
replacement, and recovery behavior below applies.

## Examples

Save the released minimal shell profile for Debian:

~~~console
$ ./bin/dotfiles config set --profile shell.minimal --platform debian
Proposed local selection:
Base: profile shell.minimal
Additional modules: none
Resolved modules for debian:
  shell.zsh
  shell.zsh.autosuggestions
  prompt.starship
Local selection saved.
Managed home configuration: unchanged.
~~~

Save an ordered explicit composition:

~~~console
./bin/dotfiles config set \
    --modules prompt.starship,shell.zsh \
    --add shell.zsh.autosuggestions \
    --platform macos
~~~

The saved TOML contains the requested profile or modules and additions. It
does not contain dependency expansion, platform, prerequisite results, plans,
paths, timestamps, or machine identity.

## Local state and effects

The state file is exactly one of:

- `$XDG_CONFIG_HOME/dotfiles/active-selection.toml` when
  `XDG_CONFIG_HOME` is non-empty.
- `$HOME/.config/dotfiles/active-selection.toml` when `XDG_CONFIG_HOME` is
  unset or empty.

A non-empty invalid `XDG_CONFIG_HOME` fails closed; the command does not fall
back to HOME. The dedicated directory and state file use modes `0700` and
`0600`. Existing paths must be real, current-user-owned, outside the repository,
and free of unsafe links or permission bits.

The command validates the complete schema-1 catalog and resolved composition,
including dependencies, conflicts, platform support, exclusive groups, and
rendered-target ownership. It does not check prerequisites or artifacts,
render configuration, inspect managed targets, plan, apply, install software,
use the network, or invoke a provider.

If the existing canonical file already has identical bytes, the command
preserves its bytes and metadata and reports:

~~~text
Local selection unchanged.
Managed home configuration: unchanged.
~~~

## Recovery and concurrency

An existing unsafe, malformed, non-canonical, or catalog-invalid state file is
never overwritten, normalized, deleted, or chmodded. Preserve or move it aside,
or repair its path and permissions, before rerunning `config set`.

An adjacent directory lock serializes cooperating `config set` processes. A
second writer fails immediately. The command never steals or removes a stale
lock; first confirm no writer is active before removing that lock manually.

Writes use a private same-directory temporary file, data and directory flushes,
and one atomic rename. Pre-rename drift that is observed preserves the external
file. A failure after rename returns an uncertain result and tells you not to
rely on the selection. Run [config doctor](doctor.md) for a read-only check of
the resulting standard file and composition; it does not repair uncertain or
invalid state.

The lock cannot serialize an editor or another non-cooperating process. A
portable rename is not compare-and-swap, so a non-cooperating write in the
final check-to-rename window may be displaced. The CLI still publishes one
complete canonical document; it never merges or publishes partial TOML.

## Exit codes

- `0` — the selection was saved or was already byte-identical.
- `2` — command syntax is invalid.
- `3` — the platform, catalog, composition, path, current state, lock, or
  observed pre-rename state is invalid.
- `4` — a required component or safe filesystem update is unavailable, or a
  post-rename result or durability operation cannot be confirmed.
- `129`, `130`, `143` — handled HUP, INT, or TERM interruption.

Errors go to standard error. Successful proposal and result output goes to
standard output and never includes raw configuration, home, source, or target
paths.

## Consume the saved selection

`resolve`, `prerequisite check`, `plan`, and `apply` now strictly load this
state when an invocation omits `--profile` and `--modules`. Either explicit
base bypasses the file completely. An invocation-only `--add` can augment the
saved intent without rewriting it. Apply still requires its own exact `yes` or
`--yes`, independently reloads state after confirmation, and recomputes the
complete plan. [Interactive saving](interactive.md) is also available.

Use [config inspect](inspect.md) to present the effective intent and
[config doctor](doctor.md) to validate narrow local-selection health. Both are
strictly read-only; saving remains separate from inspection, diagnosis, plan,
and apply.

Next: [resolve the saved composition](../resolve.md) or return to the [command
guide](../README.md).

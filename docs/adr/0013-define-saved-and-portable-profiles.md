# ADR 0013: Define saved and portable profiles

- Status: Accepted
- Date: 2026-12-04
- Supersedes: None
- Superseded by: None

## Context

At `master` commit `250aef3` the catalog has three modules and one curated
profile. [ADR 0011](0011-define-local-configuration-workflow.md) defines one
active selection and keeps portable saved profiles separate. Users need named
compositions that can be inspected, activated, and moved between machines
without carrying identity or granting apply approval. This proposal releases no
behavior and extends, but does not replace, ADR 0011. See also the
[profile contract](../profiles/README.md), [catalog contract](../catalog.md),
and [CLI reference](../cli/README.md).

## Decision

### Contents and canonical form

A saved profile is user-owned data containing only a schema and an ordered,
non-empty list of requested module identifiers:

~~~toml
schema = 1

[profile]
modules = ["shell.zsh", "shell.zsh.autosuggestions", "prompt.starship"]
~~~

The canonical format fixes the line order, spaces around `=`, a comma followed
by one space between items, and one final newline. A file allows up to 16,384
bytes and 128 modules. Readers reject noncanonical bytes, unknown keys or tables,
duplicates, NUL bytes, and executable content. They treat the payload as data.

Identifiers use the released catalog grammar. Implementations reuse the existing
identifier, canonical-selection, and resolver validation rather than adding a
second matcher. The file stores no name, curated-profile reference, dependency
closure, platform, catalog revision, timestamp, path, or machine or user
identity.

A name is the filename only. It matches `[a-z0-9]+(-[a-z0-9]+)*`, is at most 64
bytes, and is addressed only by the commands below, never as a catalog ID.

### Composing the snapshot

- A curated base expands to its explicitly requested module IDs, in order.
  Additions follow; one that repeats a curated root keeps the first occurrence.
- Explicit duplicates within `--modules` or `--add`, or across the two, fail
  under existing validation.
- Transitive dependencies are never flattened into the snapshot.
- `--profile` or `--modules` bypasses active state: it is not read.
- With neither, `save` reads and validates the active selection as ADR 0011
  consumers do; `--add` appends for this save only. A missing or invalid active
  selection fails. The active selection is not modified.

Every operation freshly resolves against the current catalog for the platform
given by `--platform`, or else detected. Dependency, conflict, exclusive-group,
ownership, and platform failures stop it before publishing state or emitting a
success result.

### Commands

~~~text
dotfiles profile save <name> [--profile <profile-id> | --modules <id,id>]
                             [--add <id,id>] [--platform macos|debian]
dotfiles profile inspect <name> [--platform macos|debian]
dotfiles profile export <name> [--platform macos|debian]
dotfiles profile import <name> [--platform macos|debian]
dotfiles config set --saved <name> [--platform macos|debian]
~~~

`import` reads standard input. Repeated options, unknown flags, missing values,
extra operands, invalid names, and combining `--saved` with `--profile`,
`--modules`, or `--add` are syntax errors (status 2). An unsupported platform
value or incompatible composition is status 3. Curated `profile list` and
`profile show` keep their behavior. The four selection consumers retain ADR 0011
selectors and precedence.

`inspect` is read-only and prints:

~~~text
Saved profile: <name>
Requested modules: <comma-separated-identifiers>
Resolved modules for <platform>:
  <module-id>
~~~

`config set --saved` validates the saved profile, then copies its module list
into the active selection as `modules`, with `additional_modules = []`. It adds
no reference to the saved profile, so later changes to either do not propagate.
ADR 0011 summary, locking, replacement, and recovery protections apply.

`export` verifies the source under the current catalog and platform. On success,
stdout contains the canonical bytes and nothing else. Validation failure writes
nothing to stdout. A failed stdout write exits nonzero (a handled failure is
status 4). The caller must discard the partial output.

For example:

~~~bash
dotfiles profile save daily --profile shell.minimal
dotfiles profile export daily > "$HOME/daily.toml"
dotfiles profile import daily-copy < "$HOME/daily.toml"
dotfiles config set --saved daily-copy
~~~

None applies, renders, installs, checks prerequisites, uses the network, or
changes managed home files. Only `config set --saved` changes active selection.

### Storage and input safety

A profile is stored as `dotfiles/profiles/<name>.toml` below the ADR 0011
configuration root. Its literal-root, containment, outside-repository,
no-symlink, and current-user ownership rules apply. CLI-created directories use
mode `0700` and files `0600`. Unsafe existing paths or permissions are refused,
not repaired.

Reading a saved profile follows ADR 0011's cooperating-user assumptions: check
type, ownership, permissions, and containment; verify that the opened descriptor
matches the checked file; and read within the size bound. Failure to verify
fails closed. Portable shell cannot rule out every same-user path race, and this
decision does not claim that it does.

`import` accepts no input path; the CLI opens no caller-named file. The caller's
shell supplies a redirect or pipe. A terminal on stdin is rejected with status 2
and a redirection usage hint. Otherwise the CLI reads at most 16,385 bytes into
a private mode-`0600` byte snapshot outside the profile store. It must reach EOF
with at most 16,384 bytes; one short read is not EOF. It checks the exact bytes,
including NUL, canonical shape, and composition before mutating profile state,
then persists only that snapshot. Read or snapshot I/O errors are status 4 and
the snapshot is removed on handled exits. Diagnostics never echo input. Input is
never executed, sourced, or templated.

### Create-only publication

`save` and `import` never replace a profile. If a safe, valid destination has
identical bytes, the result is unchanged and successful. Different bytes fail.
An unsafe or invalid destination also fails and is preserved. There is no force,
rename, or delete command in this decision.

1. Atomically create the mode-`0700` directory `dotfiles/profiles.lock`. If it
   exists, fail without waiting or removing it.
2. Recheck directory containment, types, ownership, permissions, and the
   destination.
3. Write a mode-`0600`, unpredictably named temporary file in `profiles/` whose
   name does not end in `.toml`; flush it.
4. Recheck, then publish with `link <temporary> <destination>`. The utility
   addresses the exact destination and fails if that name already exists.
   A failed link ends the operation.
5. The successful link is the commit point. Remove the temporary name, verify
   destination type, ownership, permissions, and bytes, flush the directory,
   and remove the owned lock.

For both file and directory flushes, #47 reuses `dotfiles_config_flush` behavior:
Darwin runs `sync`; Linux runs `sync -f <path>`. Pre-publication flush failure is
status 4 and publishes nothing; post-publication failure is uncertain status 4.
Success means only that the platform command succeeded, with no stronger
per-file or hardware durability guarantee.

Failure or a handled signal before the commit point publishes nothing and
removes the owned temporary file and lock. After it, the CLI does not roll back:
failed cleanup, verification, or directory flush reports uncertain status 4 and
directs the user to `profile inspect`. Durability is not claimed unless the
directory flush succeeds. Signal reporting is deferred across this phase.

An uncatchable termination may leave a lock or temporary file, including a
second link to a published profile. Neither is read as a profile. The user must
confirm no writer is active before removing the lock.

The lock serializes only cooperating CLI writers. Rechecks cannot prevent all
changes by another process running as the same user. Support is limited to local
macOS and Debian filesystems with these primitives; network and synchronized
filesystems carry no atomicity or durability guarantee.

### Portability and schemas

With the same catalog and compatible inputs, export then import preserves exact
bytes, including between compatible platforms. Every use resolves afresh. If
catalog or platform drift remains valid, the fresh resolver result applies and
may differ; saved requested bytes do not. If drift makes a module unknown or the
composition incompatible, the operation fails. Import never stores it.

Only schema 1 is defined, consistent with ADR 0009. An unsupported schema,
including a future one, has a distinct diagnostic and is never partly read,
migrated, or overwritten.

### Exit status

| Code | Meaning for these commands |
| --- | --- |
| `0` | Created, unchanged, inspected, exported, or selection saved |
| `2` | Invalid command-line syntax or name, or terminal stdin for import |
| `3` | Invalid or unsupported data, composition, platform, or unsafe path; missing profile; collision; lock held; or observed drift |
| `4` | Required component or safe filesystem operation unavailable, failed I/O, or uncertain publication |
| `129`, `130`, `143` | Handled HUP, INT, or TERM |

Malformed file content is status 3, not 2. Errors go to stderr and do not print
file contents or private paths. `config set --saved` otherwise keeps ADR 0011
status behavior.

## Implementation split and acceptance

Issue #47 delivers local profiles; issue #48 then delivers transfer. Each ships
its tests and documentation with its behavior.

| Issue | Area | Required evidence |
| --- | --- | --- |
| #47 | Composition | Curated, explicit, and active sources; overlap order; duplicates rejected; no transitive dependencies saved |
| #47 | Precedence | Explicit base never reads active state; curated list/show and existing selectors unchanged |
| #47 | Format | Exact bytes, both bounds, names, unknown fields and schemas, NUL, non-canonical input |
| #47 | Publication | Exact-path link on macOS and Debian, existing file/directory/symlink, collisions, concurrency, unsafe paths, failures and signals |
| #47 | Effects | Inspect is non-mutating; `config set --saved` copies without a reference; no apply or provider calls |
| #48 | Export | Stdout is exact bytes; invalid source emits none; write failure is nonzero |
| #48 | Import | Regular redirect and pipe succeed; limit+1, malformed, NUL, TTY, read failure, and incompatible input fail with no profile mutation or input disclosure |
| #48 | Portability | Same-catalog compatible macOS/Debian inputs preserve bytes; valid drift resolves afresh; incompatible drift fails; no identity or paths |

## Consequences

- Saved intent is portable, reviewable data, independent of later curated-profile
  membership. Users do not receive curated additions automatically.
- Create-only behavior prevents silent replacement, but changing a profile needs
  a new name or deliberate manual removal.
- Safe storage access or publication is unavailable without its primitives.

## Alternatives considered

- **Add names to the active selection:** couples a portable library to one
  machine's current choice and changes its schema.
- **Store a curated-profile reference:** follows updates, but silently changes
  the requested modules between revisions.
- **Store resolved dependencies:** preserves a closure that becomes stale and
  obscures user intent.
- **Save profiles in `.chezmoidata`:** mixes private data with reviewed catalogs.
- **Accept general TOML:** allows hand formatting, but widens parsing and input.
- **Replace with force or rename:** convenient, but risks losing a saved choice.
- **Import incompatible data for later:** aids staging, but stores unvalidated
  compositions.

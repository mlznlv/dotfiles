# Architecture

## Purpose and status

This document defines the target architecture. The read-only catalog,
discovery commands, resolver, command/artifact prerequisite checks, and
isolated selected-source renderer and planner are released. Safe selected
configuration apply, flag-based and terminal-only interactive local selection,
saved-selection consumption, effective-selection inspection, and narrow
local-selection diagnosis are also released. Application checks are released for
macOS. [ADR 0011](adr/0011-define-local-configuration-workflow.md) defines
the accepted and fully implemented Phase 4 local-selection architecture.

[ADR 0007](adr/0007-define-configuration-only-modules.md) defines the
configuration-only direction. [ADR 0009](adr/0009-define-pre-release-schema-versioning.md)
defines one strict pre-release schema for the root, modules, and profiles.
Provider requests and unreleased schema compatibility are not part of the
active contract.

## Product boundary

The target product manages explicitly selected home configuration. It does not
install, update, remove, or bootstrap shells, prompts, terminals, editors,
multiplexers, remote-access tools, runtimes, packages, package managers, or
applications.

Chezmoi is the sole rendering, diff, and application engine for managed home
configuration. The repository CLI provides tool-neutral discovery,
composition, validation, prerequisite checking, planning, and explicit apply.
It does not maintain a second state engine or invoke software installers. This
boundary reproduces repository-managed configuration, not the externally
assembled software baseline of a complete developer environment.

## System model

~~~text
target = platform facts + explicit composition + explicit additional modules
composition = curated profile | saved custom profile | explicit module set
~~~

~~~mermaid
flowchart LR
    A["Explicit CLI intent"] --> D["Deterministic resolver"]
    B["Platform facts"] --> D
    C["Module and profile catalogs"] --> D
    D --> E["Rendered-target ownership validation"]
    E --> F["Read-only prerequisite validation"]
    F --> R["Ephemeral selected-source rendering"]
    R --> G["Chezmoi configuration diff"]
    G --> H["User review and explicit intent"]
    H --> I["Chezmoi apply for selected sources"]
    F -->|"missing"| J["Actionable error; no mutation"]
~~~

## Internal shell layering

The portable Bash implementation uses explicit one-way source modules without
changing the public system model. `bin/dotfiles` is a thin bootstrap and
dispatcher over the fixed `lib/cli.sh` facade; CLI leaves separate common,
catalog, selection, configuration-command, and execution-command ownership.
The stable `lib/config-state.sh` facade loads fixed schema, storage, reader,
lock, and writer leaves. Leaves never discover or source siblings, and facade
paths are resolved from the physical repository rather than the caller's
working directory.

Every production function has one owner. A repository check limits the
entrypoint to 250 physical lines and every governed maintained source or
configuration file to 500 lines, while preserving the established command,
state, Chezmoi, privacy, and effect boundaries. This is an internal
maintainability boundary, not a new command, state format, provider layer, or
accepted-ADR change.

The POSIX AWK catalog engine uses an explicit one-way program order: common
primitives, value validation, catalog validation, resolution, output, then the
record/dispatch entry. Every leaf contains functions only, and the CLI names
each quoted `awk -f` path without includes, discovery, or generated assembly.

## Local-selection input

Released `config set` and `config interactive` write one
CLI-owned schema-1 active-selection file at
`$XDG_CONFIG_HOME/dotfiles/active-selection.toml`,
falling back to
`$HOME/.config/dotfiles/active-selection.toml` only when `XDG_CONFIG_HOME` is
unset or empty. The file records an exact profile or ordered module base plus
ordered additional modules. It stores user intent, not resolved dependencies,
platform facts, render data, plans, machine identity, or apply authorization.

Released `resolve`, `config inspect`, `prerequisite check`, `plan`, and `apply`
use one shared precedence adapter. Syntax is parsed before state access. An explicit
`--profile` or `--modules` base and its invocation `--add` remain fully
authoritative and do not derive, open, validate, or merge local state. Only an
omitted base strictly loads saved intent; an invocation `--add` then follows
saved additions in memory without persistence. The current invocation supplies
platform, which is never loaded from or written to the file.

Released config commands change only the active-selection file and necessary
owned configuration directories; users still run `plan` and `apply`
separately. They validate canonical schema-1 state, path containment,
types, ownership, modes, current catalog meaning, and byte identity. An
adjacent directory lock serializes cooperating writers, and same-directory
temporary publication, pre/post checks, and file/directory flushes provide the
accepted atomic and durability boundary. Invalid current state is never
repaired or overwritten. The lock cannot serialize non-cooperating processes,
and the portable final check-to-rename window remains irreducible.

The shared consumer reader uses the same standard-root, containment,
ownership, type, mode, canonical schema-1, identifier, and catalog contracts.
It holds and verifies the exact regular-file identity while reading, compares
repeated byte observations, and rejects observable identity or content drift.
It acquires no writer lock and creates no root, directory, file, snapshot,
temporary object, cache, or managed-home data. Missing or invalid state fails
closed with abbreviated guidance; no default, hostname choice, partial intent,
or generated data can supply selection.

Released `config interactive` is a thin input and presentation layer over the
same resolver, proposal formatter, private state comparison, and hardened state
writer as `config set`. It requires terminal stdin, presents compatible catalog
identifiers in catalog order, reads exact literal intent, and requires exact
`yes` only for a differing proposal. Cancellation does not create state, while
byte-identical valid state returns unchanged without confirmation.

Released `config inspect` is a buffered presentation over the same precedence
adapter and resolver. It prints only the effective source, requested base and
additions, and fresh deterministic module order. Explicit inspection bypasses
state; local inspection uses the strict shared reader. Released
`config doctor` always uses that reader to validate only standard storage,
canonical schema 1, stable bytes and identity, and fresh current-platform
composition. It ignores the writer lock and checks no software, artifacts,
render, plan, cache, Chezmoi state, or managed HOME. Both commands are
byte-for-byte non-mutating and privacy-safe. Chezmoi continues to own all
managed-home rendering, comparison, and application.

No persistent generated-cache consumer exists, so the contract creates no
cache and releases no reset command. A reset remains conditional on a later,
named consumer and a bounded entry allowlist. See
[ADR 0011](adr/0011-define-local-configuration-workflow.md) and the
[Phase 4 roadmap](roadmap.md#phase-4-configuration-workflow). Flag-based and
interactive saving, saved-selection consumption, inspection, and diagnosis
complete Phase 4. Phase 5 local saved profiles and their transfer follow
[ADR 0013](adr/0013-define-saved-and-portable-profiles.md).

## Neutral core

The core knows these generic concepts:

- **Platform:** detected operating-system facts used only for compatibility and
  module-declared platform data.
- **Module:** one optional, documented configuration capability.
- **Profile:** a transparent list of module identifiers.
- **Prerequisite:** a static command, application, or artifact identifier
  checked without execution.
- **Rendered target:** a home-relative file path produced by a selected chezmoi
  source.
- **Render context:** closed, invocation-local selection facts passed to
  chezmoi and removed before return.
- **Plan:** an ordered, read-only description of configuration diffs.

The core has no mandatory shell, prompt, terminal, editor, multiplexer,
remote-access client, IDE, package manager, or application. It contains generic
validation for identifiers and presence checks, not application-specific
selection or installation logic.

Catalogs are TOML. Chezmoi merges files below `.chezmoidata` into one data root,
so manifests use explicit `dotfiles.modules` and `dotfiles.profiles`
namespaces. The CLI asks chezmoi to parse TOML and then performs strict semantic
validation and deterministic resolution without applying home state.

## Optional configuration modules

Tool behavior exists only in explicitly selected modules. Dependencies express
configuration coupling, never a convenient software bundle.

| Module | What selection means | What it does not select |
| --- | --- | --- |
| `shell.zsh` | Manage selected Zsh configuration after verifying Zsh | Starship, a terminal, an editor, or Zsh installation |
| `shell.zsh.autosuggestions` | Manage the extension configuration; explicitly depends on `shell.zsh` | A package provider or unrelated shell tools |
| `shell.zsh.history`, `shell.zsh.completion`, `shell.zsh.aliases` | Manage one file of interactive Zsh settings each; explicitly depend on `shell.zsh` | Each other, or any tool that an alias or completion refers to |
| `shell.zsh.syntax-highlighting` | Let the managed `.zshrc` source the verified plugin last; explicitly depends on `shell.zsh` | Plugin installation, its other files, or autosuggestions |
| `shell.zsh.local` | Let the managed `.zshrc` source one user-owned file; explicitly depends on `shell.zsh` | The file, its content, or any other fragment |
| `prompt.starship` | Manage Starship configuration after verifying Starship | Zsh or any other shell |
| `cli.fzf`, `cli.zoxide` | Let the managed `.zshrc` activate the tool after verifying it on macOS; explicitly depend on `shell.zsh` | Each other, tool installation, or tool data |
| `editor.vim` | Manage one `.vimrc` after verifying Vim on macOS | A shell, a terminal, or any Vim plugin |
| `runtime.mise` | Manage one mise settings file after verifying mise on macOS | Zsh, tool versions, the user's mise configuration, or any installation |
| `vcs.git` | Manage one Git baseline fragment after verifying Git on macOS | Git installation, identity, signing, or any global Git file |
| `terminal.ghostty` | Manage the Ghostty appearance after verifying Ghostty on macOS | Zsh, Starship, tmux, or VS Code |
| `editor.vscode` (future) | Manage selected VS Code configuration after verifying VS Code | A terminal, shell, prompt, or extensions not explicitly modeled |
| `multiplexer.tmux` (future) | Manage selected tmux configuration after verifying tmux | A terminal, shell, or remote-access client |

Profiles contain only visible module identifiers; resolver output shows every
explicit dependency before planning.

## Prerequisite validation

The replacement for provider-install requests is static, platform-specific
prerequisite data. Command names are checked for presence without running them.
Application identifiers use a generic platform presence interface, which
[ADR 0019](adr/0019-define-macos-application-presence.md) defines for macOS. Artifact
locators use a validated root and relative path and are checked for regular-file
presence without opening, reading, sourcing, or executing the file. Values
cannot contain arguments, unsafe paths, URLs, shell syntax, hooks, executable
payloads, provider instructions, or credentials.

Schema 1 defines `share:<relative-path>` artifact locators. Relative paths
reject empty, `.` and `..` segments, globs, variables, tildes, control
characters, and shell metacharacters. [ADR 0008](adr/0008-define-portable-share-artifact-discovery.md)
defines deterministic explicit, XDG, validated HOME-derived, and generic
system data roots with strict containment and disclosure rules. It performs no
provider, registry, executable, shell-profile, or network discovery. The
released checker implements this contract for selected artifact prerequisites.

The released prerequisite command, renderer, planner, and apply path check only
resolved selected modules for the target platform. External commands are
located through absolute PATH entries. macOS applications are located in two
fixed folders; on other platforms, applications fail closed until their semantics
are accepted. Prerequisite validation is a plan and apply
precondition. A missing tool produces an error naming the module, prerequisite
kind, and identifier, with guidance to provide it outside this project. No
actionable plan or configuration mutation is produced.

The initial platform identifiers remain `macos` and `debian`. Modules declare
support and per-platform prerequisites explicitly. A future platform extends
the platform registry and generic checks; it does not make any application part
of the core. Platform detection never infers intent from a hostname, username,
or machine identity.

## Configuration ownership

Chezmoi owns all managed home files and templates. Within the catalog, one
selected module owns each normalized rendered target. The canonical key is:

~~~text
chezmoi:target:<normalized-home-relative-target>
~~~

Normalization removes the source-root prefix and template suffix and translates
supported chezmoi attributes. The ownership record also names the declaring
module. Repeated keys fail deterministically before prerequisite validation,
planning, or apply, even when their source paths or intended content differ.

## Read-only shell rendering boundary

[ADR 0010](adr/0010-define-selection-aware-shell-rendering.md) defines the
accepted rendering contract. The repository implements it as an internal,
read-only adapter; there is no public render command and no home mutation.

A render invocation translates its explicit composition into a
closed, temporary chezmoi override-data file containing only the platform,
ordered resolved module identifiers, selected source identifiers, and the
validated canonical artifact paths required by the Zsh template. Only the
autosuggestions and syntax highlighting artifacts are allowed
([ADR 0018](adr/0018-extend-the-zsh-activation-order.md)).
The file is mode `0600`, removed on every exit path, and never saved as profile,
catalog, plan, or authorization state.

The accepted ownership boundary is exact:

| Module | Rendered target | Activation responsibility |
| --- | --- | --- |
| `shell.zsh` | `.zshrc` | All Zsh startup and optional integration activation |
| `shell.zsh.autosuggestions` | `.config/zsh/autosuggestions.zsh` | Autosuggestions tool configuration only |
| `shell.zsh.history` | `.config/zsh/history.zsh` | History settings only |
| `shell.zsh.completion` | `.config/zsh/completion.zsh` | Completion and key bindings only |
| `shell.zsh.aliases` | `.config/zsh/aliases.zsh` | Shared aliases only |
| `shell.zsh.syntax-highlighting` | None | The Zsh template sources the verified plugin last |
| `shell.zsh.local` | None | The Zsh template sources one fixed user-owned file |
| `prompt.starship` | `.config/starship.toml` | Shell-independent Starship configuration only |
| `cli.fzf`, `cli.zoxide` | None | The Zsh template activates the selected tool |
| `editor.vim` | `.vimrc` | Shell-independent Vim defaults only |
| `runtime.mise` | `.config/mise/conf.d/dotfiles.toml` | Shell-independent mise settings only |
| `terminal.ghostty` | `.config/ghostty/config.ghostty` | Shell-independent Ghostty appearance only |
| `vcs.git` | `.config/git/dotfiles-baseline.inc` | One new-repository setting; the user adds the Git include |

The Zsh-owned template compares only known validated module identifiers and
never globs integration files. Autosuggestions and syntax highlighting use only
their current, fully resolved ADR 0008-contained artifacts. Starship Zsh activation appears only when
both Zsh and Starship are in the resolved explicit composition. Omitting Zsh
renders no `.zshrc`; a narrower Zsh render contains no stale optional
activation and deletes no other output.

The adapter stages only selected targets in an isolated caller-owned temporary
directory by asking chezmoi to render each validated source mapping. Static
files remain byte-identical. The result is planner input, not reusable
authority, and is never applied to a home directory.

## Configuration planning and apply flow

Steps 1–5 below are implemented by the internal renderer, steps 6–7 by the
planner, and step 8 by the released apply path.

1. Resolve the effective explicit or strictly loaded saved composition for the
   detected or requested platform.
2. Validate static catalog data, platform compatibility, and dependencies.
3. Normalize rendered targets and reject ownership collisions.
4. Check only prerequisites declared by selected modules, without executing
   them.
5. Build the sanitized ephemeral render context.
6. Ask chezmoi for status limited to exact selected target paths, with private
   invocation state and user customization disabled.
7. Print a stable, path-sanitized plan ordered by rendered target and module.
8. On explicit apply intent, recompute all preconditions and the diff, then ask
   chezmoi to apply only those selected paths.

A plan step contains an ordinal, module identifier, canonical target, action,
and validated source identifier. Every effect is a chezmoi-managed
configuration effect. There are no package, provider-installation, download,
or package-manager steps. A completely empty selected-target comparison prints
`No changes.`

Planning accepts only the current invocation's literal, canonical HOME. It
rejects unsafe selected target types and path links, captures raw Chezmoi
status privately, and assembles public output only after every status record
maps to one selected owner. Unexpected, duplicate, out-of-order, deletion, or
unselected records fail without partial plan output. The autosuggestions
artifact is revalidated immediately before comparison and must resolve to the
same canonical contained regular file used by the fresh render.

Apply requires the exact interactive answer `yes`, or explicit `--yes` for
non-interactive input. It first prints the complete current plan, then rebuilds
every catalog, prerequisite, artifact, context, render, and comparison fact
after confirmation. Canonical records, selected-source mappings, context,
artifact identity, rendered bytes, and private snapshots of changed destination
base bytes must match the privately retained first pass before mutation begins.
Saved-intent apply also independently reloads the state and compares its exact
identity, bytes, and effective selection with the first-pass private authority.

Chezmoi applies one changed selected target at a time in plan order with user
configuration, custom tools, prompts, externals, scripts, recursion, and
unselected targets excluded. Apply rechecks destination safety immediately
before each invocation, including equality with the fresh base snapshot for an
update, and verifies the resulting regular file byte-for-byte against the fresh
render before counting it completed. Before the first replacement, it copies the
current bytes of every update target to user-only local state and verifies each
copy; a failure stops apply with no managed file changed
([ADR 0022](adr/0022-preserve-replaced-files-on-apply.md)).
Autosuggestions is revalidated again
immediately before the Zsh-owned `.zshrc` target. The first failure stops later
invocations and reports completed, failed, and unattempted targets without
rollback. Repeated apply converges idempotently.

## State, safety, and privacy

The target system derives state from versioned catalogs and chezmoi source
state, generic prerequisite presence, and current selected destination state.
The planner disables local chezmoi configuration and custom diff behavior. It
has no custom state database. The schema-1 active-selection file is a narrow
CLI-owned intent document, not managed-home or plan state. `config set` and
`config interactive` are its only writers. Apply adds copies of replaced files
below `replaced/` in the same state directory. They are recovery data for the
user. `backup list` only reports their count and size, and `backup prune`
deletes older runs after confirmation
([ADR 0023](adr/0023-list-and-prune-preserved-copies.md)). The five selection-consuming
commands are strict read-only consumers only when an explicit base is omitted;
doctor is an always-local narrow diagnostic. Disposable generated caches must
not become authority.

- Catalog and imported profile data are static and never evaluated as code.
- Render data is closed, ephemeral, sanitized, and never authority.
- Raw comparison output and ephemeral planner state remain mode-restricted and
  are removed before the planner returns.
- The persistent active-selection document is mode `0600` below a mode-`0700`
  dedicated directory and contains only canonical selection intent.
- Copies of replaced files are mode `0600` below mode-`0700` directories, can
  hold private content, and are never printed or exported. Only a confirmed
  `backup prune` deletes them, and only valid run directories.
- Displayed-plan authority, apply output, fresh render data, cache, and
  apply-private state remain mode-restricted and are removed on success,
  cancellation, failure, and handled signals.
- Plans and logs exclude secrets, usernames, hostnames, private addresses, and
  machine identity.
- Unsupported module/platform combinations fail before configuration changes.
- Missing tools fail closed and never trigger installation.
- Commands display intended configuration changes before mutation.
- Apply recomputes that intent after confirmation and delegates only exact
  changed selected targets to Chezmoi.
- Managed state is additive or convergent and never destructively cleans
  unrelated files.

## Documentation contract

Every module, profile, and CLI command is documented with its implementation.
Documentation distinguishes released behavior from proposed and planned
behavior. Architecture decisions are recorded in [ADRs](adr/README.md), layout
in [repository structure](repository-structure.md), and delivery order in the
[roadmap](roadmap.md).

## Decisions

- [ADR 0001: Use chezmoi as the foundation](adr/0001-use-chezmoi-as-the-foundation.md)
- [ADR 0002: Use modules and profiles for composition](adr/0002-use-modules-and-profiles-for-composition.md)
- [ADR 0003: Use TOML for declarative catalogs](adr/0003-use-toml-for-declarative-catalogs.md)
- [ADR 0004: Enforce single-provider ownership](adr/0004-enforce-single-provider-ownership.md)
- [ADR 0005: Provide a thin dotfiles CLI](adr/0005-provide-a-thin-dotfiles-cli.md)
- [ADR 0006: Define the Phase 3 execution contract](adr/0006-define-phase-3-execution-contract.md)
- [ADR 0007: Define configuration-only modules](adr/0007-define-configuration-only-modules.md)
- [ADR 0008: Define portable share artifact discovery](adr/0008-define-portable-share-artifact-discovery.md)
- [ADR 0009: Define pre-release schema versioning](adr/0009-define-pre-release-schema-versioning.md)
- [ADR 0010: Define selection-aware shell rendering](adr/0010-define-selection-aware-shell-rendering.md)
- [ADR 0011: Define the local configuration workflow](adr/0011-define-local-configuration-workflow.md)
- [ADR 0012: Consolidate development on master](adr/0012-consolidate-development-on-master.md)
- [ADR 0013: Define saved and portable profiles](adr/0013-define-saved-and-portable-profiles.md)
- [ADR 0014: Allow standalone optional tool modules](adr/0014-allow-standalone-optional-tool-modules.md)
- [ADR 0015: Define macOS workstation profiles](adr/0015-define-macos-workstation-profiles.md)
- [ADR 0017: Allow one user-owned Zsh include](adr/0017-allow-one-user-owned-zsh-include.md)
- [ADR 0018: Extend the Zsh activation order](adr/0018-extend-the-zsh-activation-order.md)
- [ADR 0019: Define macOS application presence](adr/0019-define-macos-application-presence.md)
- [ADR 0020: Extend the development workstation profile](adr/0020-extend-the-development-workstation-profile.md)
- [ADR 0021: Name branches and commits by change type](adr/0021-name-branches-and-commits-by-change-type.md)

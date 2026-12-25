# Roadmap

This roadmap describes delivery order, not calendar commitments. Each phase
must remain small enough for review and must meet its acceptance criteria
before dependent work begins.

## Phase 1: Architecture foundation

**Status:** Complete.

**Objective:** replace the legacy implementation with a clean, documented
foundation.

**Deliverables:**

- Architecture, repository structure, accepted ADRs, and phased roadmap.
- MIT license and public contribution, security, and conduct policies.
- Documentation templates for modules, profiles, and CLI commands.
- Issue and pull-request templates.
- Automated Markdown, link, and secret validation.

**Acceptance criteria:**

- The pull request contains no executable dotfiles implementation.
- The legacy tree is absent from the replacement branch.
- Documentation consistently describes planned behavior as planned.
- Documentation and secret-scanning checks pass.

**Non-goals:** installation, catalog parsing, provider integration, or home
configuration.

## Phase 2: Catalog and resolver

**Status:** Verified.

**Objective:** implement a read-only core that discovers and resolves catalog
entries.

**Deliverables:**

- Thin Bash CLI skeleton.
- TOML module and profile schemas with validation.
- Platform detection for macOS and Debian-family Linux.
- Deterministic dependency, conflict, and exclusive-group resolution.
- Commands for help, module listing, profile listing, and resolution previews.
- Unit and fixture tests plus command documentation.

**Acceptance criteria:**

- Identical inputs produce identical ordered results.
- Invalid identifiers, cycles, conflicts, and unsupported platforms fail with
  actionable messages.
- All commands are read-only.
- No provider is invoked.

**Non-goals:** installation or configuration changes.

**Depends on:** phase 1.

## Phase 3: Minimal shell vertical slice

**Status:** Complete.

**Objective:** prove end-to-end planning and safe application of explicitly
selected configuration, without installing or converging software.

**Implementation increments:**

1. **Execution contract:** accept ADR 0006 and specify an initial integration
   schema, ownership,
   provider boundaries, plan ordering, apply safety, paths, and command
   contracts. Historical documentation increment, partially superseded by ADR
   0007. Depends on Phase 2.
2. **Shell catalog composition (complete):** release modules shell.zsh,
   shell.zsh.autosuggestions, and prompt.starship plus profile shell.minimal
   under the accepted schema, with validation and resolution fixtures. Depends
   on the accepted execution contract.
   Before the next product increment, formalize `next` as the integration
   branch and retain `master` as the stable branch.
3. **Configuration-only contract (complete):** accept ADR 0007, define optional
   tool modules, static prerequisites, rendered-target ownership, and the
   explicit migration from provider requests. Documentation only. Blocks every
   later increment.
4. **Schema and catalog migration (complete):** implemented static
   prerequisites and converted the three production modules and fixtures.
   The later pre-release simplification collapses all active manifests to
   schema 1 and removes compatibility for unreleased iterations. Depends on
   ADRs 0007 and 0009.
5. **Provider-neutral artifact discovery gate (complete):** accepted ADR 0008
   with explicit, XDG, validated HOME-derived, and generic system data roots
   plus deterministic safety, containment, disclosure, and non-invocation test
   requirements. Documentation only.
6. **Prerequisite validation (partially complete):** implemented generic,
   read-only command and artifact checks for selected shell compositions with
   actionable errors, deterministic ADR 0008 discovery, and no invocation.
   Application checks were deferred to Phase 6, where
   [ADR 0019](adr/0019-define-macos-application-presence.md) defines them for
   macOS. Depends on the schema migration and accepted ADR 0008.
7. **Selection-aware shell rendering gate (complete):** accepted ADR 0010
   with ephemeral render data, exact shell-target ownership, deterministic
   optional activation, artifact-path privacy, and non-destructive deselection
   semantics. Documentation only; blocks managed shell sources.
8. **Read-only shell rendering (complete):** implemented the ephemeral context
   adapter, selected Zsh, autosuggestions, and Starship sources, manifest source
   ownership, and macOS/Debian coverage for byte-stable rendering, containment,
   canonical quoting, privacy, cleanup, and stale state without home mutation.
   Depends on accepted ADR 0010 and prerequisite validation.
9. **Deterministic configuration planning (complete):** implemented
   `dotfiles plan` with fresh prerequisite and artifact validation, exact
   selected-target Chezmoi comparison, stable privacy-safe create/update
   effects, no-change behavior, and macOS/Debian safety and non-mutation
   coverage. Depends on prerequisite validation and shell configuration.
10. **Safe configuration apply (complete):** implemented `dotfiles apply` with
   exact interactive and non-interactive intent, post-confirmation fresh-plan
   verification, one-target-at-a-time Chezmoi application, byte verification,
   stop-on-failure reporting, signal cleanup, and macOS/Debian idempotency
   coverage. Depends on all earlier Phase 3 increments.

Each increment is one focused pull request and updates its command, module, or
profile documentation in the same change. Implementation increments branch from
and integrate into `master`, each through an explicitly owner-reviewed pull
request. The earlier provider-observation increment is superseded and must not
be implemented. Saved plans, rollback, software installation, and destructive
removal remain outside every increment.

**Acceptance criteria:**

- A supported target with prerequisites already present can preview and apply
  the explicitly selected configuration.
- A missing prerequisite fails before a plan eligible for apply or mutation.
- Zsh, autosuggestions, and Starship configuration works after a new shell
  starts when those modules are selected.
- A second apply is idempotent.
- No software is installed, upgraded, or removed, and no unrelated file changes.

**Non-goals:** software installation, provider adapters, workstation
applications, remote access, or broad configuration sets.

**Depends on:** phase 2.

## Phase 4: Configuration workflow

**Status:** Complete.

**Objective:** make normal setup possible without editing TOML.

**Deliverables:**

- Interactive and flag-based configuration commands.
- A dedicated CLI-owned schema-1 active-selection file and validation.
- Inspect and doctor commands.
- Clear separation between changing choices and applying them.
- A generated-cache reset only if a real cache consumer is first accepted and
  implemented.

**Implementation increments:**

1. **Architecture gate (complete):** accepted
   [ADR 0011](adr/0011-define-local-configuration-workflow.md), which defines
   local-selection purpose, storage, schema, precedence, command effects,
   filesystem safety, diagnostics, and cache boundaries. Documentation only.
2. **Flag-based local selection (complete):** implemented the private
   configuration-state library and `config set` with isolated macOS and Debian
   coverage. Depends on accepted ADR 0011 and is the first implementation
   increment it unlocks.
3. **Interactive local selection (complete):** implemented exact, terminal-only
   selection, deterministic compatible inventory, no-change preflight, and
   confirmation on the same state library. Depends on increment 2.
4. **Saved-selection consumption (complete):** `resolve`, `prerequisite check`,
   `plan`, and `apply` load local intent only when an invocation omits an
   explicit base. Explicit-selector precedence, invocation-only additions,
   strict read-only state safety, and all fresh Phase 3 checks remain intact.
   Depends on increment 2 and follows increment 3.
5. **Inspect and doctor (complete):** implemented read-only effective-selection
   inspection and narrow standard local-state diagnosis through the shared
   precedence adapter, strict reader, and resolver. Exact output, privacy,
   path safety, drift, descriptor, lock-preservation, macOS/Debian, and zero-
   mutation coverage is included. Depends on increment 2 and the consuming-
   command contract in increment 4.
6. **Generated-cache reset (conditional):** implement only after a named cache
   consumer and exact entry allowlist are accepted and implemented. Otherwise
   defer this increment indefinitely.

**Acceptance criteria:**

- A user can select a profile and optional modules entirely through the CLI.
- Configuration changes never apply system changes implicitly.
- Local settings contain no secrets or repository-visible machine identity.
- Invalid combinations are rejected before apply.
- Explicit selectors remain independent of saved local state.
- Effective intent is inspectable without checking software or managed HOME.
- Local-selection health is diagnosable without repair or broader system
  health checks.

**Depends on:** phase 3.

Phase 5 delivered portable import and export for saved profiles. Phase 6
delivered the workstation work. Generated-cache reset requires an accepted
persistent consumer and a bounded allowlist.

## Cross-phase maintenance gate: Production shell decomposition

**Status:** Complete; required before Phase 5 implementation.

The production CLI and local-selection state monoliths are decomposed into
fixed, source-only modules with one-way loader order and one owner per
function. `bin/dotfiles` remains the thin executable entrypoint, while
`lib/config-state.sh` remains the stable state-library facade. Automated
guards enforce a 250-line entrypoint limit, a 500-line limit for every
production shell file, Bash syntax, modes, fixed loader membership, duplicate
function absence, source-time effects, arbitrary-CWD loading, and paths with
spaces or shell metacharacters.

This maintenance gate changes no public behavior, accepted ADR, schema,
catalog, state path, effect boundary, or provider ownership. Phase 5 remained
unstarted while the gate was implemented and did not begin before it merged
into `next`.

## Cross-phase maintenance gate: Behavioral test-suite decomposition

**Status:** Complete; required before Phase 5 implementation.

The five behavioral suites that exceeded 500 lines retain their stable
top-level entrypoints and exact assertion behavior while using explicit,
ordered support-and-case layouts. Automated guards enforce a 500-line limit on
every recursive test shell, a 150-line decomposed-runner limit, complete fixed
manifests, recursive syntax, internal modes, one function owner, source-safe
support, stable-runner-only execution, and arbitrary-CWD/copied-path behavior.

This second maintenance gate changed no product behavior, command, output,
status, schema, catalog, state, production ownership, or accepted ADR. Phase 5
remained planned and unstarted and did not begin before the gate merged into
`next`.

## Cross-phase maintenance gate: Catalog and source-size decomposition

**Status:** Complete; required before Phase 5 implementation.

The POSIX AWK catalog engine and saturated maintainability checker/test are
decomposed into fixed, one-owner leaves behind their stable entrypoints. A
repository-wide guard enforces a 500-physical-line maximum for every regular
maintained file below the catalog, workflow, executable, managed-home,
library, script, and test roots, with the existing 250-line CLI entrypoint and
150-line decomposed-runner limits retained.

This final maintenance gate changes no product behavior, command, output,
status, schema, catalog data, state, managed target, ownership boundary, or
accepted ADR. This gate was required before Phase 5 could begin.

## Phase 5: Saved and shared profiles

**Status:** Complete under [ADR 0013](adr/0013-define-saved-and-portable-profiles.md).
Issues #47 and #48 delivered local profile storage and portable transfer.

**Objective:** let users preserve and share custom compositions safely.

**Deliverables:**

- Local profile save, inspect, and explicit selection.
- Portable profile export and import with a versioned schema.
- Strict validation of imported profile data before publication.

Repository-scoped storage remains a future design question. It would need its
own ownership and precedence rules.

**Acceptance criteria:**

- A custom composition round-trips without semantic changes.
- Exported profiles contain no local paths, secrets, or machine identity.
- Import never applies changes.
- Missing or incompatible modules produce actionable errors.

**Depends on:** phase 4 and all three merged cross-phase maintenance gates.

## Phase 6: Personal and developer workstations

**Status:** Complete. [ADR 0015](adr/0015-define-macos-workstation-profiles.md)
defines the first slice, and issue #50 delivered it: the macOS profiles
`personal.workstation` and `development.workstation` and the standalone macOS
module `vcs.git`. Later increments added modules for Zsh, command-line tools, mise,
Vim, and Ghostty.

**Objective:** support the personal MacBook Air and developer Mac Pro roles
through explicit profiles.

**Delivered initial slice:**

- `personal.workstation` requests `shell.zsh` and `shell.zsh.autosuggestions`.
- `development.workstation` first requested the same modules plus `vcs.git`.
- `vcs.git` manages one fragment, `~/.config/git/dotfiles-baseline.inc`, that
  sets the default branch for new repositories. The user or provisioning adds
  the Git include; Dotfiles changes no global Git file.

**Delivered module increments:**

- Zsh history, completion, aliases, syntax highlighting, and one user-owned
  include, in the activation order of
  [ADR 0018](adr/0018-extend-the-zsh-activation-order.md).
- `cli.fzf`, `cli.zoxide`, and `runtime.mise`.
- `editor.vim` and `terminal.ghostty`, with macOS application checks under
  [ADR 0019](adr/0019-define-macos-application-presence.md).
- `development.workstation` requests these modules, except the user-owned include,
  under [ADR 0020](adr/0020-extend-the-development-workstation-profile.md).
- Apply keeps a copy of each file that it replaces, under
  [ADR 0022](adr/0022-preserve-replaced-files-on-apply.md). `backup list` and
  `backup prune` manage those copies under
  [ADR 0023](adr/0023-list-and-prune-preserved-copies.md).

**Not delivered in this phase:** tmux and any further CLI, editor, or terminal
configuration. Each shared setting needs its own issue, use case, and fixture.
Broader role-specific documentation and platform tests follow the same rule.

**Deliverables:**

- Personal-client and developer-workstation profiles.
- Curated configuration modules for CLI, version-control, editors, terminals,
  and runtimes.
- Chezmoi-managed configuration and static prerequisite validation for
  explicitly selected tools such as Ghostty.
- Role-specific documentation and platform tests.

**Acceptance criteria:**

- Profiles share modules without duplicated configuration.
- Personal and developer choices remain explicit and inspectable.
- Rendered-target ownership validation prevents duplicate configuration
  management.
- Apply remains idempotent on supported macOS targets.

**Depends on:** phase 5.

## Phase 7: Remote development hosts

**Status:** In progress. [ADR 0016](adr/0016-define-remote-development-host-contract.md)
defines the contract. It selects only the Git baseline qualified for `debian`
and a `development.remote` profile. Both are delivered. The run on an isolated
guest is still pending. The deliverables below describe the candidate scope, not
a commitment.

**Delivered initial slice:**

- Issue #52 qualified the existing `vcs.git` for `debian`, with the same fragment
  as on macOS. There is no remote-only module.
- Issue #53 added the [`development.remote`](profiles/development/remote.md)
  profile, which requests only `vcs.git`, and its compatibility matrix. A test
  fails when a remote profile reaches a module that breaks the headless rules.

**Pending:** a recorded run on an isolated guest. Until then, the matrix calls
every Debian-family member `declared` and none `evidenced`.

**Deferred:** a focused issue can propose each of these with evidence of a need.

- The `server.general` profile, until a module with a server-only need is accepted.
- tmux.
- The OpenSSH client, which also needs its own ADR.
- `prompt.starship`, `shell.zsh`, and every `shell.zsh.*` module in remote
  profiles.
- `cli.fzf`, `cli.zoxide`, `runtime.mise`, `editor.vim`, and `terminal.ghostty`,
  which stay macOS-only.

**Rejected:** the OpenSSH server, Tailscale, and operations and container modules.
A module for one of them needs a later ADR that supersedes the decision.

**Objective:** support Ubuntu, Kali, and other Debian-family homelab guests.

**Deliverables:**

- Remote developer and general server profiles.
- OpenSSH, Tailscale, tmux, shell, operations, and container modules.
- Headless and remote-session validation.
- Debian-family compatibility matrix.

**Acceptance criteria:**

- Remote profiles do not request macOS-only resources.
- Kali-specific differences are explicit rather than inferred from a hostname.
- Remote access changes are planned safely and cannot lock out an active user
  without an explicit acknowledgement.
- Repeated apply converges.

**Depends on:** phases 5 and 6.

## Phase 8: Security and hypervisor roles

**Status:** Planned.

**Objective:** add narrowly scoped hardened and Proxmox-host compositions.

**Deliverables:**

- Security-lab and hypervisor-host profiles.
- Security, network, and operations modules with explicit risk notes.
- Guardrails for privileged and connectivity-affecting changes.
- Recovery documentation.

**Acceptance criteria:**

- Proxmox infrastructure, guests, storage, and cluster lifecycle remain outside
  scope.
- Privileged changes require an explicit preview and acknowledgement.
- Recovery paths are tested and documented.
- No profile weakens a target by default.

**Depends on:** phase 7.

## Phase 9: Hardening and release

**Status:** Planned.

**Objective:** prepare the implementation on `master` for a stable public
release.

Development integrates directly into `master`, which is the active, stable, and
only integration branch, as recorded in
[ADR 0012](adr/0012-consolidate-development-on-master.md). A release identifies a
commit on `master` rather than a promotion merge. The `legacy` branch remains
only as a read-only recovery snapshot.

**Deliverables:**

- End-to-end clean-machine tests and upgrade tests.
- Versioning, changelog, release, and support policies.
- Configuration-source integrity and failure-recovery tests.
- Release-readiness checklist and legacy-branch removal decision.

**Acceptance criteria:**

- Supported targets pass configuration and idempotency tests.
- Security and privacy review has no unresolved high-risk findings.
- Documentation matches the released CLI.
- A production release and legacy-branch removal each require an explicit
  maintainer decision.

**Depends on:** all previous phases.

# Contributing

Contributions that improve portability, safety, documentation, or a clearly scoped capability are welcome.

Follow the roadmap in dependency order. Do not implement work before its architecture and acceptance criteria are agreed.

## Branches

- `master` is the active, stable, and only integration branch. Create every
  branch from its latest commit and target every pull request to `master`.
- `legacy` is a read-only recovery snapshot. Never modify it or target it with
  pull requests.

Task branches use the `<type>/<description>` form from
[Commits and branches](#commits-and-branches) and are deleted after merge.

The legacy branch may be removed after the new implementation has passed its
recovery window and no rollback need remains.

## Workflow

1. Read the [architecture](docs/architecture.md) and relevant [ADRs](docs/adr/README.md).
2. Open an issue for material design changes or new module categories.
3. Update `master`, then create a focused branch from its latest commit.
4. Keep the pull request limited to one roadmap outcome and target it to
   `master`.
5. Update documentation and tests in the same pull request as behavior.
6. Use clear, English commit messages.
7. Run the repository checks.
8. Complete the pull request checklist.

Every implementation, maintenance, documentation, dependency, and release pull
request is based on the current `master` and targets `master`. The repository
owner reviews and explicitly approves before merge, and the task branch is
deleted afterward.

There is no separate integration branch. A change is integrated when its pull
request merges into `master`, so keep each one small enough to review and green
before requesting approval.

Catalog and CLI changes require chezmoi. Validate them with:

~~~text
bash scripts/check.sh
~~~

## Commits and branches

- Write commit subjects as [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):
  `<type>[(<scope>)][!]: <description>`, in English and the imperative mood, without a trailing
  period, at most 72 characters. Use `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`,
  `ci`, `chore`, `style` or `revert`. Mark a breaking change with `!` and a `BREAKING CHANGE:`
  footer.
- Name a branch `<type>/<short-kebab-description>` with the same types, for example
  `fix/quota-reset-parsing`.
- Title a pull request like a commit subject: a squash merge turns the title into the commit.
- Leave out every trace of the AI tools used: no `Co-Authored-By` trailer, author or
  "Generated with" line that names a model or an assistant, in commits or pull requests.
- Delete a branch once its pull request is merged. Never rewrite history that is already on the
  default branch.

ADR 0021 records this decision.

## Verification checkpoint

Record the exact PR revision, command and observed result for each applicable check. Run
the relevant linters, tests and end-to-end CLI fixtures. CI runs `actionlint` with
ShellCheck, `zizmor --offline .github/workflows`, and the history leak scan. Explain any
blocked or skipped check. Agent feedback complements this evidence.

Core CI tests the exact pull request head or pushed commit in a `Head revision`
job after verifying the checkout SHA. A pull request also runs a `Merge revision`
job that checks out and verifies the event merge commit. Each revision runs the
full core checks in its own fresh hosted job per operating system, and results
are never reused across revisions, even when the trees are identical. The merge
check covers the event snapshot. An up-to-date branch rule is needed to require
fresh checks after the base branch advances.

The published `Read-only core (<os>)` checks are final gates that run no
repository code and need both worker jobs. A gate passes only for a pull request
where both workers succeeded, or for a push where the head worker succeeded and
the merge worker was skipped. Failed, skipped, cancelled or missing results,
and any other event, fail the gate. The gates share the aggregate result of
each worker matrix. A cancelled worker makes its dependency result `cancelled`, so the gate fails.

For changed dependencies, tooling, workflows or runner images, verify the publisher,
latest compatible stable release, immutable version or checksum, and matching pins or
locks. Use the actual tool output for advisory, lint and regression evidence. Keep
installer and runtime ownership within the existing configuration-only contract.

## Architecture changes

A durable or cross-cutting decision requires an ADR. Copy the [ADR template](docs/adr/0000-template.md), choose the next number, and explain the context, decision, consequences, and alternatives.

Do not silently reverse an accepted ADR. Add a new ADR that supersedes it.

## Decision log

The [decision log](docs/decision-log/README.md) records smaller choices that do not need an ADR. Its README explains when an entry is needed and how to add one.

- An author who settles a question that the issue left open adds an entry in the same pull request.
- A reviewer checks that the question was really open, that the options are genuine and that the reason holds.

## Modules

A module contribution must include:

- A category-correct, stable dotted ID.
- A manifest in the matching category directory.
- Documentation mirroring the manifest path.
- Explicit platforms, dependencies, conflicts, and ownership.
- Tests for resolution, planning, application, and verification as applicable.
- Security, privacy, and removal behavior.

Read the [module contract](docs/modules/README.md) before proposing a module.

## Profiles

A profile contribution must include its explicit module composition, purpose, supported targets, security boundary, and documentation. A profile groups capabilities; it must not contain installation logic.

Read the [profile contract](docs/profiles/README.md).

## CLI commands

Every command must ship with:

- Built-in help.
- A command reference page.
- Examples and exit codes.
- Tests for read-only or mutating behavior.
- A clear statement of files and state it may change.

Read the [CLI contract](docs/cli/README.md).

## Maintained source structure

Every regular maintained file below `.chezmoidata/`, `.github/workflows/`,
`bin/`, `home/`, `lib/`, `scripts/`, and `tests/` is limited to 500 physical
lines, including comments, blank lines, and an unterminated final line.
`bin/dotfiles` is limited to 250 lines. Decomposed stable test runners plus
`scripts/check-maintainability.sh` and `tests/maintainability.sh` are limited
to 150 lines. The rule is independent of extension, rejects NUL bytes, and
rejects physical lines longer than 1,000 bytes so binary or minified
representations cannot evade reviewable module boundaries.

Narrative documentation, accepted ADRs, licenses, governance files, and
machine-generated lock or vendor artifacts are outside this automated rule by
semantic category. This is not a per-file allowlist. Split a responsibility
into a narrow module before it approaches its limit; never meet a budget by
combining statements, deleting useful diagnostics or comments, weakening
error handling, renaming an extension, or generating maintained source.

## Production shell structure

Keep production Bash cohesive and reviewable. Split by one-owner
responsibility before growth reaches the standing maintained-source limit.

CLI and config-state facades use documented, explicit, fixed source lists in
one-way dependency order. Do not add globs, directory scans, PATH or
current-working-directory lookup, environment-selected modules, dynamic
evaluation, autoloading, or circular source edges. Each production function
has one owner, source-only libraries are non-executable and silent when
sourced, and `bin/dotfiles` remains executable with a direct-execution guard.

Run both the focused architecture guard and the complete regression suite:

~~~text
bash scripts/check-maintainability.sh
bash scripts/check.sh
~~~

## Test shell structure

Every maintained test file below `tests/`, recursively, is limited to 500
physical lines. A decomposed stable top-level suite runner is additionally
limited to 150 physical lines. Split an oversized suite into one
non-executable, source-safe `support.sh` and cohesive non-executable case
files; keep the existing top-level runner path as the only public entrypoint.

Each runner records one fixed ordered manifest and uses explicit, quoted
sources resolved from its physical path. Support loads first, performs no work
when merely sourced, and exposes explicit root allocation and initialization.
The runner allocates its private root, immediately installs its cleanup trap,
initializes the remaining fixtures, and then sources cases in manifest order in
one shell. It also owns the final summary. Cases execute assertions in that
order; they do not source files, install traps, define helpers, finalize, or exit.

When adding a case, add its path once to the runner manifest and fixed source
list. Do not use globs, scans, dynamic or environment-selected loading, sibling
sources, or direct fragment execution. `scripts/check.sh` syntax-checks every
test shell recursively but executes only stable top-level runners.

## Repository automation

The repository ships Claude Code configuration in `.claude/`. It allows
read-only CLI commands and denies `apply`, `profile save`, `profile import`,
`config set`, `config interactive`, `backup prune`, and direct calls to
`chezmoi`, `brew`, or `mise`. `profile export` and `backup list` are neither
allowed nor denied, so they ask for approval.
The CLI invokes chezmoi as a subprocess. The permission rules apply to commands
Claude calls directly. A direct `chezmoi execute-template` call can run
arbitrary commands through the `output` template function.

To apply real home configuration deliberately, opt in through
`.claude/settings.local.json`, which is not committed. Mutation stays a local
choice rather than a repository default.

A hook runs `scripts/check-maintainability.sh` and `scripts/check-branch-policy.sh`
after Write and Edit tool changes below the governed roots, reporting without
blocking. It does not run the full gate, which takes about five minutes, and it
does not see a file rewritten through Bash. Contributor commands for adding an
ADR, a catalog entry, a CLI command, or a manifest field live in
`.claude/skills`.

## Security and privacy

Never commit credentials, private keys, certificates, real hostnames, IP addresses, Tailscale identity, private registry configuration, or machine-specific identity.

Report vulnerabilities according to [SECURITY.md](SECURITY.md), not through a public issue.

## Scope discipline

Keep the project minimal:

- One owner per capability.
- No destructive cleanup.
- No hidden profiles or machine-name conditions.
- No unsupported compatibility layers.
- No unrelated refactors in feature pull requests.

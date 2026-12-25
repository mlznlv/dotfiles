# Dotfiles

Choose the shell settings you want on macOS or Debian-family Linux.
Preview each file change before applying it with chezmoi.

[User guide](docs/user-guide/README.md) · [Profiles](docs/profiles/README.md) · [Modules](docs/modules/README.md) · [Command reference](docs/cli/README.md)

![Select a profile or module, preview the file changes and confirm before applying.](docs/overview.svg)

## Start here

With Bash and [chezmoi](https://www.chezmoi.io/) installed, run these read-only
commands from the repository root. Start with one module to see the smallest plan.

~~~sh
./bin/dotfiles profile list
./bin/dotfiles plan --modules shell.zsh
~~~

The plan lists the affected paths without printing file contents. If a
prerequisite is missing, install it separately and run the plan again.

> [!IMPORTANT]
> To apply the example above, use `./bin/dotfiles apply --modules shell.zsh`
> and confirm the plan. Always use the project CLI for these files. Avoid
> running `chezmoi apply` directly. Dotfiles never installs software.

## Goals

- Compose managed configuration from independently selectable modules.
- Provide curated profiles without preventing custom compositions.
- Keep one owner for every rendered configuration target.
- Make every change inspectable, repeatable, and safe to reapply.
- Keep secrets, machine identity, and private infrastructure outside Git.

## Target platforms

The planned targets are:

- macOS
- Debian-family Linux, including Debian, Ubuntu, and Kali
- A narrowly scoped Proxmox host role in a later roadmap phase

Support will be introduced incrementally and documented per module.

## Architecture

The system will combine platform facts with an explicit module composition.
Each tool configuration is optional, and chezmoi remains the only managed
home-configuration engine. Selected modules verify that their tools already
exist but never install or update software. The repository reproduces managed
configuration, not the external software baseline of a complete environment.

Read the [architecture](docs/architecture.md) and
[architecture decisions](docs/adr/README.md) for the normative design and
proposals under review.

## Commands

With chezmoi available, users and contributors can inspect and resolve the shell catalog:

~~~text
./bin/dotfiles help
./bin/dotfiles catalog validate
./bin/dotfiles module list --all
./bin/dotfiles profile list --all
./bin/dotfiles resolve --profile shell.minimal --platform debian
./bin/dotfiles config set --profile shell.minimal --platform debian
./bin/dotfiles config interactive --platform debian
./bin/dotfiles config inspect --platform debian
./bin/dotfiles config doctor --platform debian
./bin/dotfiles prerequisite check --platform debian
./bin/dotfiles plan --platform debian
./bin/dotfiles apply --platform debian
~~~

Discovery, resolution, prerequisite checking, and planning are read-only.
Planning compares only selected targets and does not print their contents.
`config set` and `config interactive` change only the CLI-owned local
active-selection file. `config inspect` presents effective intent and fresh
resolution; `config doctor` validates only the standard selection file and
composition. `resolve`, `prerequisite check`, `plan`, and `apply`
strictly load it only when `--profile` and `--modules` are omitted; either
explicit base bypasses local state. Interactive saving requires terminal stdin
and exact `yes` confirmation when the proposed state differs.
`apply` prints and recomputes the complete plan, requires exact interactive
`yes` or `--yes`, and changes only verified selected home targets through
Chezmoi. No command installs packages or calls software providers.

## Documentation

- [User guide](docs/user-guide/README.md)
- [Architecture](docs/architecture.md)
- [Catalog](docs/catalog.md)
- [Roadmap](docs/roadmap.md)
- [Repository structure](docs/repository-structure.md)
- [Modules](docs/modules/README.md)
- [Profiles](docs/profiles/README.md)
- [Command guide](docs/cli/README.md)
- [Contributing](CONTRIBUTING.md)
- [Security](SECURITY.md)

## Project status

The architecture foundation and minimal schema-1 shell vertical slice are
complete: explicit composition, prerequisites, isolated rendering,
deterministic planning, safe idempotent selected apply, and flag-based and
terminal-only interactive local selection, saved-selection consumption,
inspection, and diagnosis are established. Phase 4 is complete. Local saved
profiles can be exported and imported. Phase 6 is complete. It added the macOS
`personal.workstation` and `development.workstation` profiles, and Git, Zsh,
command-line, runtime, editor, and terminal modules for macOS. Apply now keeps a
copy of each file that it replaces.
Phase 7 is in progress. It added the Git module for Debian-family Linux and the
`development.remote` profile for headless hosts. No run on a real remote guest is
recorded yet. Repository-shared profiles and a stable release remain later
[roadmap](docs/roadmap.md) increments.

Development integrates directly into `master`, the active, stable, and only
integration branch. See [Contributing](CONTRIBUTING.md) for the branch
workflow.

## License

Licensed under the [MIT License](LICENSE).

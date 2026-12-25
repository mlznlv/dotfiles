# Profiles

Profiles are transparent, named compositions of module identifiers. This page
defines their contract. The production catalog releases `shell.minimal`, the
macOS-only `personal.workstation` and `development.workstation`, and
`development.remote` for Debian-family hosts. Catalog
entries below tests/fixtures are test data, not curated profiles.

## Composition types

- **Curated profile:** reviewed in the repository for a documented user intent.
- **Saved custom profile:** captured from a user's explicit composition.
- **Explicit module set:** composed for one operation without first saving it.
- **Additional modules:** explicit additions to a base composition.

Profiles use composition, not inheritance. They contain no executable code and
do not silently select another profile based on a machine name.

Profiles contain only explicit module identifiers. They never contain software
installation behavior, prerequisite declarations, provider choices, or hidden
platform defaults. Selecting a platform does not select a profile or tool.

## Layout

Profiles are grouped by intent.

~~~text
.chezmoidata/profiles/
├── shell/
│   └── minimal.toml
├── personal/
│   └── workstation.toml
├── development/
│   ├── remote.toml
│   └── workstation.toml
└── homelab/
~~~

The released profiles are:

- [shell.minimal](shell/minimal.md), containing shell.zsh,
  shell.zsh.autosuggestions, and prompt.starship.
- [personal.workstation](personal/workstation.md), containing shell.zsh and
  shell.zsh.autosuggestions on macOS.
- [development.workstation](development/workstation.md), containing the complete
  shell, command-line tools, mise, Starship, Vim, Ghostty, and Git modules on
  macOS, under [ADR 0020](../adr/0020-extend-the-development-workstation-profile.md).
- [development.remote](development/remote.md), containing the Git module for
  headless Debian-family hosts, under
  [ADR 0016](../adr/0016-define-remote-development-host-contract.md).

Later curated profiles can represent:

- Broader personal MacBook Air settings for browsing, routines, and homelab
  access.
- A general homelab server, once a module with a server-only need is accepted.
- Narrow security-lab and hypervisor-host targets.

These are explicit choices, not automatic experience levels.

See the [catalog contract](../catalog.md) for the strict TOML schema and path rules.

## Resolution

A profile records requested module identifiers. The resolver expands
dependencies, validates compatibility and conflicts, and shows the ordered
resolved set. Saving records only the requested set, which remains the portable
source of intent.

Unknown, unavailable, or incompatible modules must produce an actionable error.
Importing or selecting a profile never applies system changes.

The resolved set contains exactly the requested identifiers plus dependencies
declared by those modules. For example, a profile may visibly request Zsh,
autosuggestions, and Starship; Starship remains independent of Zsh, and the
Ghostty module appears only when listed explicitly.

## Save and share

Local saved profiles are available and follow
[ADR 0013](../adr/0013-define-saved-and-portable-profiles.md). They are private
to the machine, live outside version control, and store only requested module
identifiers:

- [`profile save`](../cli/profile/save.md) creates one without replacing any.
- [`profile inspect`](../cli/profile/inspect.md) validates and resolves it.
- [`config set --saved`](../cli/config/set.md#select-a-saved-profile) copies it
  into the active selection.

Transfer moves the same canonical, versioned data between machines:

- [`profile export`](../cli/profile/export.md) writes it to standard output.
- [`profile import`](../cli/profile/import.md) validates standard input and
  stores it without executing or applying it.

A repository can carry an exported profile as ordinary data. Import it to use
it in the local profile store. Repository-scoped storage is a separate design
question.

Exports must exclude usernames, hostnames, private addresses, local absolute
paths, secrets, tokens, prerequisite overrides, and provider credentials.

## Documentation requirement

Every curated profile is introduced or changed with a matching page below this
directory, covering each applicable section of
[the profile documentation template](template.md).

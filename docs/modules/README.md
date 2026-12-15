# Modules

Modules are the smallest documented, selectable units of capability. This page
defines their contract. The production catalog releases the modules
[listed below](#catalog-layout). Catalog entries below tests/fixtures are test
data, not product modules.

Under the configuration-only contract accepted in ADR 0007, a module is one
optional, tool-specific configuration capability. The core selects none by
default: Zsh, Starship, Ghostty, VS Code, tmux, and every other tool require an
explicit module selection.

## Categories

Initial categories are:

| Category | Purpose |
| --- | --- |
| shell | Interactive shells and shell extensions |
| prompt | Prompt renderers and prompt configuration |
| terminal | Terminal applications and interfaces |
| multiplexer | Persistent terminal sessions |
| cli | General command-line utilities |
| vcs | Version-control tools and configuration |
| editor | Editors and editor integration |
| remote | Remote access clients and services |
| network | Private networking and network utilities |
| runtime | Language runtimes and versioned development tools |
| container | Container clients and engines |
| operations | Host inspection and operational tooling |
| security | Defensive and security-lab tooling |

The category is organizational and forms the first segment of the module
identifier. It does not select modules automatically.

## Catalog layout

Manifests are grouped by category.

~~~text
.chezmoidata/modules/
├── shell/
│   └── zsh/
│       ├── zsh.toml
│       ├── aliases.toml
│       ├── autosuggestions.toml
│       ├── completion.toml
│       ├── history.toml
│       ├── local.toml
│       └── syntax-highlighting.toml
├── cli/
│   ├── fzf.toml
│   └── zoxide.toml
├── editor/
│   └── vim.toml
├── prompt/
│   └── starship.toml
├── runtime/
│   └── mise.toml
├── terminal/
│   └── ghostty.toml
└── vcs/
    └── git.toml
~~~

Module pages mirror that identifier hierarchy.

~~~text
docs/modules/
├── shell/
│   └── zsh/
│       ├── zsh.md
│       ├── aliases.md
│       ├── autosuggestions.md
│       ├── completion.md
│       ├── history.md
│       ├── local.md
│       └── syntax-highlighting.md
├── cli/
│   ├── fzf.md
│   └── zoxide.md
├── editor/
│   └── vim.md
├── prompt/
│   └── starship.md
├── runtime/
│   └── mise.md
├── terminal/
│   └── ghostty.md
└── vcs/
    └── git.md
~~~

The available pre-release modules are:

- shell.zsh
- shell.zsh.autosuggestions, depending on shell.zsh
- shell.zsh.aliases, shell.zsh.completion, shell.zsh.history,
  shell.zsh.local, and shell.zsh.syntax-highlighting, depending on shell.zsh and
  macOS-only
- cli.fzf and cli.zoxide, depending on shell.zsh and macOS-only
- editor.vim, standalone and macOS-only
- prompt.starship
- runtime.mise, standalone and macOS-only
- terminal.ghostty, standalone and macOS-only
- vcs.git, standalone and macOS-only

Their metadata and dependencies are available for discovery and resolution.
Their selected sources are available to the internal isolated renderer and the
public read-only planner. Public apply can converge only freshly recomputed,
confirmed selected targets; no public render command exists.

## Manifest contract

Schema 1 declares resolution metadata:

- Schema version and stable identifier.
- Human-readable name, summary, and documentation path.
- Supported platform families.
- Dependencies, conflicts, and optional exclusive group.

~~~toml
[dotfiles.modules."shell.zsh"]
schema = 1
id = "shell.zsh"
name = "Zsh"
summary = "Interactive Zsh shell experience"
docs = "docs/modules/shell/zsh/zsh.md"
platforms = ["macos", "debian"]
depends = []
conflicts = []
exclusive_group = "shell.primary"
~~~

Schema 1 is the pre-release production contract. It includes static platform
command, application, or artifact prerequisite identifiers and chezmoi source
selections. A production module declares the sources of the targets that it owns,
or none when its complete effect is a Zsh activation (ADR 0018). No
earlier integration iteration is a compatibility contract. See the [catalog
contract](../catalog.md).

When one module identifier is the namespace prefix of another, manifests use a
matching directory hierarchy. `shell.zsh` is stored at
`.chezmoidata/modules/shell/zsh/zsh.toml`, while its
`shell.zsh.autosuggestions` descendant is stored beside it as
`autosuggestions.toml`. Their pages use the corresponding
`docs/modules/shell/zsh/zsh.md` and `docs/modules/shell/zsh/autosuggestions.md`
paths. This changes no public identifier. A module without a module namespace
prefix, such as `prompt.starship`, remains directly below its category
directory.

This namespace is an explicit schema-1 mapping, not an inference from the set
of modules currently present. Future namespace roots require an explicit
contract change before use.

## Module boundaries

A module represents one user-visible configuration capability, not software
installation. A selected module may verify that its tool already exists, but it
never installs, updates, or removes that tool.

Dependencies express configuration requirements only. `prompt.starship` does
not depend on `shell.zsh`. `terminal.ghostty` selects no shell, prompt, or
multiplexer, and a future `editor.vscode` module must not do so either.
Platform-specific prerequisites and templates stay inside the selected module.

Use a profile when the only purpose is to group selectable modules. Do not
create a grouping module with no capability of its own.

A module must not:

- Select itself from a hostname, username, or hidden machine rule.
- Install or update packages, runtimes, providers, or applications.
- Encode commands, arguments, URLs, hooks, scripts, or credentials as
  prerequisites.
- Own a rendered target assigned to another module.
- Include secrets, tokens, private keys, or machine identity.
- Run imported or catalog-supplied executable text.
- Remove unmanaged resources.
- Duplicate configuration already owned by another module.

## Documentation requirement

Every module is introduced or changed with a matching page below this
directory, covering each applicable section of
[the module documentation template](template.md).

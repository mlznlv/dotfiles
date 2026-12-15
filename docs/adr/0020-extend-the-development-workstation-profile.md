# ADR 0020: Extend the development workstation profile

- Status: Accepted
- Date: 2026-12-15
- Supersedes: ADR 0015 (the module list of `development.workstation` only)
- Superseded by: None

## Context

[ADR 0015](0015-define-macos-workstation-profiles.md) gave
`development.workstation` the smallest useful module list: the shared shell and a
Git baseline. It postponed terminal, editor, and runtime settings until a shared
need was demonstrated.

Phase 6 has since released modules for exactly the configuration that the
developer workstation uses: Zsh history, completion, aliases, and syntax
highlighting, command-line tools, mise, Vim, and Ghostty. With the old list, the
profile replaces a working `.zshrc` with one that lacks most of it. A user had to
add ten modules by hand to get a complete shell.

## Decision

`development.workstation` requests these modules:

| Area | Modules |
| --- | --- |
| Shell | `shell.zsh`, `shell.zsh.history`, `shell.zsh.completion`, `shell.zsh.aliases`, `shell.zsh.autosuggestions`, `shell.zsh.syntax-highlighting` |
| Runtime and tools | `runtime.mise`, `cli.fzf`, `cli.zoxide` |
| Prompt | `prompt.starship` |
| Editor and terminal | `editor.vim`, `terminal.ghostty` |
| Version control | `vcs.git` |

`shell.zsh.local` is not part of the profile, because
[ADR 0017](0017-allow-one-user-owned-zsh-include.md) requires an explicit choice. mise is listed openly, so the rule of
[ADR 0014](0014-allow-standalone-optional-tool-modules.md) that no profile adds it
implicitly still holds.
`personal.workstation` and `shell.minimal` do not change.

A new module does not join the profile automatically. Each addition needs a
reviewed change to this list.

## Consequences

- One profile gives a developer Mac a complete, consistent environment.
- The profile now needs every listed tool. If one is missing, the plan names it
  and stops before any change. Users who do not want a tool select the modules
  that they need and save that composition as their own profile.
- A stored selection of this profile follows the new list, so its next plan has
  more targets and prerequisites. Apply replaces existing files at those paths
  after confirmation and keeps no backup. A saved profile keeps its old list.
- The earlier composition stays available as
  `--profile personal.workstation --add vcs.git`.

## Alternatives considered

- **Keep the small profile:** no new prerequisites, but it does not describe a
  developer workstation and makes every user repeat the same additions.
- **Add a second, larger profile:** keeps the old result, but leaves two developer
  profiles whose difference is only history.
- **Make missing tools optional:** convenient, but contradicts the rule of ADR 0007
  that a missing prerequisite stops the plan.

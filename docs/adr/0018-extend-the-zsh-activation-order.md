# ADR 0018: Extend the Zsh activation order

- Status: Accepted
- Date: 2026-12-15
- Supersedes: ADR 0010 (activation order, shell source mappings, and the artifact path rule of the render context only)
- Superseded by: None

## Context

[ADR 0010](0010-define-selection-aware-shell-rendering.md) defines the
activation order for three modules. The macOS workstations also use shared
history, completion, aliases, syntax highlighting, fzf, zoxide, and mise. Some
of these depend on each other's position. For example, zoxide completions need
an initialized completion system, and syntax highlighting must register after
everything else that changes the command line.

Each new module could define its own position. A single order is easier to
review and test.

## Decision

### Activation order

The Zsh-owned template emits activations in this order, for selected modules
only:

1. Zsh core configuration.
2. `shell.zsh.history`
3. `shell.zsh.completion`
4. `shell.zsh.aliases`
5. `shell.zsh.autosuggestions`, its configuration and then its artifact.
6. `runtime.mise`
7. `cli.atuin`
8. `cli.fzf`
9. `cli.zoxide`
10. `prompt.starship`
11. `shell.zsh.local`
12. `shell.zsh.syntax-highlighting`

The relative order of the modules from ADR 0010 does not change. mise comes
before the command-line tools, because it can provide them. The order is
explicit in the template and never follows from identifier sorting.

This list reserves positions. It does not add a module to the catalog or to a
profile. Each module still needs its own pull request with a manifest,
documentation, and tests.

### Modules with a managed file

`shell.zsh.history`, `shell.zsh.completion`, and `shell.zsh.aliases` depend on
`shell.zsh`. Each owns one file below `.config/zsh/`, and the template sources
that fixed path. `runtime.mise` and `cli.atuin` follow
[ADR 0014](0014-allow-standalone-optional-tool-modules.md).

### Modules with only an activation

`cli.fzf`, `cli.zoxide`, `shell.zsh.local`, and `shell.zsh.syntax-highlighting`
own no rendered target. Their complete effect is a Zsh activation, so they
depend on `shell.zsh`. This is a real configuration dependency. It also means
that every selection of such a module has at least one target to plan.

A tool with its own managed configuration file stays independent of Zsh, as
ADR 0014 defines.

### Artifact paths in the render context

The render context may contain one resolved artifact path for each of these
fixed pairs of module and locator:

| Module | Locator |
| --- | --- |
| `shell.zsh.autosuggestions` | `share:zsh-autosuggestions/zsh-autosuggestions.zsh` |
| `shell.zsh.syntax-highlighting` | `share:zsh-syntax-highlighting/zsh-syntax-highlighting.zsh` |

Every rule of ADR 0010 for the autosuggestions path applies to both: full
resolution, containment, quoting, disclosure, and a new check before comparison
and before apply. The context stays closed. A path for an unlisted or unselected
pair is an error.

## Testable consequences

- Existing compositions render the same bytes as before.
- Each activation appears once when its module is selected, and never otherwise.
- With every listed catalog module selected, the activations appear in the
  order above.
- Selecting both artifact modules plans and applies both activations.
- Replacing either artifact between plan and apply stops before mutation.

## Consequences

- New Zsh integrations have a reviewed position before they are written.
- The template grows by one fixed condition for each module.
- A tool outside this list needs a new decision.
- The artifact code must support two fixed pairs instead of one.

## Alternatives considered

- **Decide the position in each module pull request:** less text now, but the
  result depends on merge order.
- **Sort by module identifier:** automatic, but puts syntax highlighting before
  other integrations and ignores real dependencies.
- **Add an order field to the manifest:** flexible, but lets catalog data
  control shell startup and changes the schema.
- **Keep fzf and zoxide independent of Zsh:** matches ADR 0014 literally, but a
  selection without Zsh would then have no effect and no target.

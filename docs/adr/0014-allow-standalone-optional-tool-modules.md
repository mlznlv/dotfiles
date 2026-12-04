# ADR 0014: Allow standalone optional tool modules

- Status: Proposed
- Date: 2026-12-04
- Supersedes: None
- Superseded by: None

## Context

Some tools have useful global configuration without Zsh, and also offer Zsh
integration. Atuin and mise are two candidates. ADR 0010 defines rendering and
activation for the existing shell modules, but not for these tools.

This ADR is a proposal. It is not binding while Proposed, and merging this
document does not accept it. It does not change the roadmap or any accepted
ADR, and it adds no module, managed-home file change, command, test, or released
behavior.

## Decision

The following is proposed.

### Standalone modules

An optional tool module can be selected on its own:

- It does not depend on `shell.zsh` only because it supports Zsh.
- It owns only its tool configuration target.
- `shell.zsh` remains the only owner of `.zshrc` and its activation lines.
- Activation appears only when both `shell.zsh` and the tool are selected.
- Selecting the tool alone never creates or changes `.zshrc`.
- No profile, including `shell.minimal`, adds either tool implicitly.
- Deselection follows ADR 0010: existing files are not deleted.

ADR 0007 still applies. The repository manages configuration only. It does not
install or update tools. Command prerequisites are static names checked without
running the command. Tools keep ownership of their runtime state, which must
not enter the repository.

### Candidate modules

| Field | Atuin | mise |
| --- | --- | --- |
| Identifier | `cli.atuin` | `runtime.mise` |
| Manifest | `.chezmoidata/modules/cli/atuin.toml` | `.chezmoidata/modules/runtime/mise.toml` |
| Documentation | `docs/modules/cli/atuin.md` | `docs/modules/runtime/mise.md` |
| Chezmoi source | One, set by implementation | `home/dot_config/mise/config.toml` |
| Managed target | One, set by implementation | `.config/mise/config.toml` |
| Platforms | `macos`, `debian` | `macos`, `debian` |
| Command prerequisite | `atuin` | `mise` |
| Dependencies and conflicts | None | None |
| Exclusive group | None | None |

### Candidate Atuin configuration

~~~toml
auto_sync = false
update_check = false
~~~

This ADR does not prescribe a configuration path or a fixed initialization line
for all Atuin versions. The implementation must prove, for its supported version
on a fresh configuration, the one target Atuin actually reads and the activation
flags it accepts. It must avoid silent fallback to a legacy path and avoid
unsupported switches.

See the official Atuin
[configuration](https://docs.atuin.sh/main/configuration/config/) and
[initialization](https://docs.atuin.sh/main/reference/init/) references.

### Candidate mise configuration

~~~toml
[settings]
auto_install = false
~~~

No other mise setting or table is proposed. The candidate Zsh activation is:

~~~zsh
eval "$(mise activate zsh)"
~~~

See the official mise
[settings](https://mise.jdx.dev/configuration/settings.html) and
[activation](https://mise.jdx.dev/cli/activate.html) references.

### Activation order and PATH

The order for existing modules stays as ADR 0010 defines it. New activations
would fit into it as follows, including only selected modules:

1. Zsh core configuration.
2. Zsh autosuggestions configuration and artifact.
3. mise activation.
4. Atuin activation.
5. Starship activation.

When mise and Atuin are both selected with Zsh, mise must come before Atuin.
This order is explicit. It must not rely on module identifier sorting, and it
does not create a dependency between the modules.

Atuin also works as an independent selection. Without mise selected, `atuin`
must already be available on `PATH` by another means. Selecting both modules
does not install Atuin through mise or relax either command prerequisite. The
prerequisite check still uses `PATH` as it is when the repository command runs.

## Evidence required for implementation

A future implementation pull request must record the tool versions it tested
and show that those versions accept the configuration keys and activation flags it
uses. For Atuin, it must include the fresh-configuration proof of the target and
flags described above.
This ADR does not claim any supported or released version.

It must also show, on each claimed platform:

- successful activation of each tool alone with Zsh;
- successful activation of both, with mise first, including when `atuin` is
  made available by mise activation;
- Atuin activation without mise, using an independently provided `PATH`;
- tool-only selection that leaves `.zshrc` unchanged;
- Zsh-only selection that emits neither new activation;
- unchanged output for existing modules and `shell.minimal`; and
- missing prerequisites that fail without running the tool or changing files.

Repository fixtures remain isolated and do not run these tools. Evidence from
real activation must be recorded separately and contain no private data.

## Consequences

- Users could manage either tool configuration without adopting Zsh.
- Zsh template changes would be needed for the fixed activation order.
- Users remain responsible for installing and operating both tools.
- Candidate settings and flags may change before acceptance or implementation.
- Work remains subject to the approved roadmap.

## Alternatives considered

- **Make each tool depend on Zsh:** simpler activation, but prevents standalone
  configuration.
- **Let each tool add startup fragments:** competes with Zsh ownership.
- **Make Atuin depend on mise:** prevents independently provided installations.
- **Add the tools to `shell.minimal`:** makes optional adoption implicit.

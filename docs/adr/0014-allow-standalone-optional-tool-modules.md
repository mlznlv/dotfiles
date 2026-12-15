# ADR 0014: Allow standalone optional tool modules

- Status: Accepted
- Date: 2026-12-15
- Supersedes: None
- Superseded by: None

## Context

Some tools have useful global configuration without Zsh, and also offer Zsh
integration. Atuin and mise are two candidates. ADR 0010 defines rendering and
activation for the existing shell modules, but not for these tools.

This ADR was proposed on 2026-12-04. It adds no module, managed-home file
change, command, test, or released behavior by itself.

## Decision

### Standalone modules

An optional tool module that owns a configuration target can be selected on its
own. [ADR 0018](0018-extend-the-zsh-activation-order.md) covers tools whose only
effect is a Zsh activation. For a standalone module:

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

### Modules

| Field | Atuin | mise |
| --- | --- | --- |
| Identifier | `cli.atuin` | `runtime.mise` |
| Manifest | `.chezmoidata/modules/cli/atuin.toml` | `.chezmoidata/modules/runtime/mise.toml` |
| Documentation | `docs/modules/cli/atuin.md` | `docs/modules/runtime/mise.md` |
| Chezmoi source | One, set by implementation | `home/dot_config/mise/conf.d/dotfiles.toml` |
| Managed target | One, set by implementation | `.config/mise/conf.d/dotfiles.toml` |
| Platforms | `macos`, `debian` | `macos`, `debian` |
| Command prerequisite | `atuin` | `mise` |
| Dependencies and conflicts | None | None |
| Exclusive group | None | None |

### Atuin configuration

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

### mise configuration

~~~toml
[settings]
auto_install = false
idiomatic_version_file_enable_tools = ["node", "python"]
~~~

The first setting keeps installation an explicit user action. The second lets
mise read the version files that it supports for Node.js and Python. These
include `.nvmrc`, `.node-version`, `.python-version`, `.python-versions`, and
`devEngines` in `package.json`. No other mise setting or table is accepted.

The target is a fragment in mise's `conf.d` folder, not `config.toml`. mise writes
the changes of `mise use --global` and `mise settings set` to `config.toml`, so a
managed copy of that file would remove them on the next apply. Tool versions and
all other global settings stay in the user-owned `config.toml`, which takes
precedence over the fragment. When no `config.toml` exists, mise writes to the
fragment instead. The module page must tell the user to create the file first.

The Zsh activation is:

~~~zsh
eval "$(mise activate zsh)"
~~~

See the official mise
[settings](https://mise.jdx.dev/configuration/settings.html) and
[activation](https://mise.jdx.dev/cli/activate.html) references.

### Activation order and PATH

[ADR 0018](0018-extend-the-zsh-activation-order.md) defines the complete
activation order. mise and Atuin come after autosuggestions and before Starship.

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

- Users can manage either tool configuration without adopting Zsh.
- The Zsh template needs changes for the fixed activation order.
- Users remain responsible for installing and operating both tools.
- A setting or flag that the supported version rejects needs a new decision
  before implementation.
- Work remains subject to the approved roadmap.

## Alternatives considered

- **Make each tool depend on Zsh:** simpler activation, but prevents standalone
  configuration.
- **Let each tool add startup fragments:** competes with Zsh ownership.
- **Make Atuin depend on mise:** prevents independently provided installations.
- **Add the tools to `shell.minimal`:** makes optional adoption implicit.

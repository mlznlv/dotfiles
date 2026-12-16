# Starship

- Status: Available for discovery, resolution, prerequisite checking,
  internal read-only rendering, configuration planning, and selected apply
- Category: prompt
- Supported platforms: macOS and Debian-family Linux
- Documentation owner: repository maintainer

## Purpose and result

`prompt.starship` declares the cross-shell Starship prompt as an independent
prompt layer. Apply can converge its selected configuration, but no command
installs Starship.

## Dependencies and conflicts

The module has no dependencies or declared conflicts and belongs to the
`prompt.primary` exclusive group. A profile may combine it with any compatible
shell module.

## Prerequisites and managed configuration

The schema-1 manifest declares `starship` on macOS and Debian.
`prerequisite check` locates an external executable file through absolute PATH
entries without invoking it.

Accepted ADR 0010 assigns this module only
`home/dot_config/starship.toml`, rendered as `.config/starship.toml`. The
configuration disables the extra blank prompt line and these context modules:
`package`, `aws`, `gcloud`, `azure`, `kubernetes`, `openstack`,
`docker_context`, `localip`, `nats`, `pulumi`, `terraform`, `netns`, `container`,
and `singularity`. They add noise in most folders, and some show account or
cluster names. All other modules keep the Starship defaults. Starship remains selectable without Zsh and never
owns `.zshrc`.
When both modules are in one resolved explicit composition, the Zsh-owned
template emits exactly one static `starship init zsh` activation. The internal
renderer produces these targets only in isolated output.

With Zsh, `starship` must be on `PATH` before `.zshrc` runs. Add its folder in your
`~/.zprofile`, because apply replaces `.zshrc` and the `PATH` lines in it.

## Options

There are no module options. To use another configuration on one machine, export
`STARSHIP_CONFIG` with the path of your own file. With Zsh, you can do this in the
file of [`shell.zsh.local`](../shell/zsh/local.md).

## Plan, apply, verification, and recovery

Inspect metadata, preview only the Starship-owned target, then explicitly apply
the same selection with:

~~~console
./bin/dotfiles module show prompt.starship
./bin/dotfiles resolve --modules prompt.starship --platform debian
./bin/dotfiles prerequisite check --modules prompt.starship --platform debian
./bin/dotfiles plan --modules prompt.starship --platform debian
./bin/dotfiles apply --modules prompt.starship --platform debian
~~~

The plan can report create or update for `.config/starship.toml`, or
`No changes.` Apply never selects or inspects `.zshrc`; it confirms and verifies
only `.config/starship.toml`. Correct invalid input or a reported failure and
rerun the command. Completed targets are not rolled back.

## Platform, security, and privacy notes

Only macOS and Debian-family Linux are supported. Discovery uses no network,
privilege, provider process, secret, or machine identity. Software installation
is outside the product boundary.

## Tests and known limitations

Schema, current ownership, discovery, explicit resolution, profile resolution,
isolated command-presence tests, and macOS/Ubuntu CI cover this module. Isolated
Starship-only and Zsh-composed rendering, planning, and apply are covered,
including selected-path scope, confirmation, byte verification, idempotency,
and zero unrelated HOME mutation.

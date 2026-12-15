# mise

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: runtime
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`runtime.mise` sets two shared mise defaults. mise reads the version files that
existing projects already have, and a missing tool version is never installed
without your request.

For Node.js and Python, mise reads `.nvmrc`, `.node-version`, `.python-version`,
`.python-versions`, and `devEngines` in `package.json`.

When `shell.zsh` is also selected, interactive Zsh activates mise.

This module follows [ADR 0014](../../adr/0014-allow-standalone-optional-tool-modules.md)
and [ADR 0018](../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module is standalone. It has no dependencies, no declared conflicts, and no
exclusive group. Selecting it alone never creates or changes `.zshrc`.

## Prerequisites and managed configuration

The schema-1 manifest declares the `mise` command. The module alone owns
`home/dot_config/mise/conf.d/dotfiles.toml`, rendered as
`.config/mise/conf.d/dotfiles.toml`:

~~~toml
[settings]
auto_install = false
idiomatic_version_file_enable_tools = ["node", "python"]
~~~

mise loads this folder together with `~/.config/mise/config.toml`. Your
`config.toml` takes precedence, and Dotfiles never touches it. With Zsh selected,
the Zsh-owned template adds `eval "$(mise activate zsh)"`.

## Before the first apply

- Make sure that `~/.config/mise/config.toml` exists. An empty file is enough.
  Without it, `mise use --global` and `mise settings set` write to the managed
  file, and the next apply removes those changes.
- Make sure that `mise` is on `PATH` before `.zshrc` runs. The standalone
  installer places it in `~/.local/bin`. Add that folder in your `~/.zprofile`.
  The managed `.zshrc` does not add it.

## Options

There are no module options. Set your own values in `~/.config/mise/config.toml`.

## Plan, apply, verification, and recovery

~~~console
./bin/dotfiles prerequisite check --modules runtime.mise --platform macos
./bin/dotfiles plan --modules runtime.mise --platform macos
./bin/dotfiles apply --modules runtime.mise --platform macos
mise settings get auto_install
mise settings get idiomatic_version_file_enable_tools
~~~

The last two commands print `false` and `["node", "python"]`, unless your
`config.toml` sets other values. In a project with an uninstalled version, run
`mise install` yourself.

Deselecting the module leaves its file in place. Delete the file to return to the
mise defaults.

## Platform, security, and privacy notes

This release supports macOS. ADR 0014 also allows Debian, which needs its own
qualification. The module stores no tool versions, tokens, or trusted paths.
Activation runs the `mise` command at each shell start, and mise then evaluates
the configuration of the current folder under its own trust rules.

## Tests and known limitations

Resolution, standalone targets, the exact activation and its position, missing
mise, and idempotency are covered without running mise. The pull request that
added the module records a check with a real mise version.

The target path is fixed below `~/.config`. If you export `XDG_CONFIG_HOME` with
another folder, mise reads its global configuration there and ignores the managed
file in most projects, without a message.

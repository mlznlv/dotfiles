# Zsh syntax highlighting

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Category: shell
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Purpose and result

`shell.zsh.syntax-highlighting` colors a command while you type it. For example,
an unknown command and a missing quote are visible before you press Enter.

This module follows [ADR 0018](../../../adr/0018-extend-the-zsh-activation-order.md).

## Dependencies and conflicts

The module depends on `shell.zsh`. It has no declared conflicts and no exclusive
group. It works with and without `shell.zsh.autosuggestions`.

## Prerequisites and managed configuration

The schema-1 manifest declares the `zsh` command and the artifact
`share:zsh-syntax-highlighting/zsh-syntax-highlighting.zsh`. The module owns no
rendered target. When it is selected, the Zsh-owned template sources the resolved
artifact path as the last line of `.zshrc`, because the plugin must load after
everything else that changes the command line.

The artifact follows the same rules as the one of autosuggestions
([ADR 0008](../../../adr/0008-define-portable-share-artifact-discovery.md)).
Dotfiles finds a contained regular file, quotes its path, and checks it again
before comparison and before it writes `.zshrc`. It never opens the file.

If the plugin is outside the default share roots, name the folder that contains
`zsh-syntax-highlighting`:

~~~console
export DOTFILES_SHARE_ROOTS="$HOME/.local/share/zsh/plugins"
~~~

The named folder must contain the real plugin files. A link to a folder elsewhere,
which some package managers create, is reported as missing. Then name the folder
that the link points into. If that path contains a version, run apply again after
each upgrade of the plugin.

## Options

There are no module options. To change a color, use the file of
[`shell.zsh.local`](local.md), which Zsh reads before the plugin:

~~~zsh
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[comment]='fg=cyan'
~~~

## Plan, apply, verification, and recovery

~~~console
./bin/dotfiles prerequisite check --modules shell.zsh.syntax-highlighting --platform macos
./bin/dotfiles plan --modules shell.zsh.syntax-highlighting --platform macos
./bin/dotfiles apply --modules shell.zsh.syntax-highlighting --platform macos
~~~

The plan shows only `.zshrc`. To verify, open a new terminal and run
`whence -w _zsh_highlight`, which prints `_zsh_highlight: function`.

Deselecting the module removes the line on the next apply. If you move or remove
the plugin, run apply again. Until then, each new shell reports the missing file.

## Platform, security, and privacy notes

This release supports macOS. The plugin is external code that runs in every
interactive shell. Dotfiles does not install, update, or inspect it. The check
covers only the named file. The plugin also loads files from its `highlighters`
folder, and an incomplete installation fails at shell startup.

## Tests and known limitations

Resolution, the quoted activation and its last position, the combination with
autosuggestions, a missing plugin, a path that changes before comparison or
during apply, and idempotency are covered with placeholder files.

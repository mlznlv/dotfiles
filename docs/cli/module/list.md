# List modules

[Command guide](../README.md) / Modules / List

Discover modules available for the current machine or another supported target.

Available · Read-only · Chezmoi required.

## Usage

~~~text
dotfiles module list [--platform macos|debian | --all]
~~~

| Option | Meaning |
| --- | --- |
| no option | Detect the current platform and show compatible modules |
| `--platform macos` | Show modules compatible with macOS |
| `--platform debian` | Show modules compatible with Debian-family Linux |
| `--all` | Show every module without platform filtering |

Do not combine `--platform` and `--all`.

## Examples

~~~console
./bin/dotfiles module list
./bin/dotfiles module list --platform debian
./bin/dotfiles module list --all
~~~

The production catalog prints the released modules as tab-separated rows in
identifier order. `--platform macos` and `--all` print every module:

~~~text
cli.fzf            fzf         Fuzzy search keys and completion for Zsh
cli.zoxide         zoxide      Directory jumps by frequency for Zsh
editor.vim         Vim         Small Vim defaults for quick edits
prompt.starship    Starship    Cross-shell prompt renderer
runtime.mise       mise        Version files of existing projects without automatic installs
shell.zsh          Zsh         Interactive Zsh shell experience
shell.zsh.aliases    Zsh aliases    Short commands for listing files and Git
shell.zsh.autosuggestions    Zsh autosuggestions    Interactive command suggestions for Zsh
shell.zsh.completion    Zsh completion    Native completion menu and key bindings
shell.zsh.history    Zsh history    Large shared history without duplicates
shell.zsh.local    Zsh local include    One user-owned file for private Zsh settings
shell.zsh.syntax-highlighting    Zsh syntax highlighting    Colors for commands while you type them
terminal.ghostty   Ghostty     Shared appearance for the Ghostty terminal
vcs.git            Git         Git baseline for new repositories
~~~

Modules that support only macOS, such as `shell.zsh.local` and `editor.vim`, do
not appear with `--platform debian`.

## Exit codes

- `0` — listing completed, including an empty result.
- `2` — the options are invalid.
- `3` — platform detection or catalog validation failed.
- `4` — chezmoi is unavailable.

Next: [inspect a module](show.md) or return to the
[command guide](../README.md).

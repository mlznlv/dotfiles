# Development workstation

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Intended targets: macOS developer machines
- Supported platforms: macOS
- Documentation owner: repository maintainer

## Intent and expected result

`development.workstation` gives a developer Mac a complete environment: an
interactive shell, command-line tools, version files of existing projects, a
prompt, an editor, a terminal, and a Git baseline. You can preview and apply it
explicitly. It installs none of the software that it configures.

This profile follows
[ADR 0020](../../adr/0020-extend-the-development-workstation-profile.md), which
extends the first version from
[ADR 0015](../../adr/0015-define-macos-workstation-profiles.md).

## Requested modules

| Area | Modules |
| --- | --- |
| Shell | [`shell.zsh`](../../modules/shell/zsh/zsh.md), [`.history`](../../modules/shell/zsh/history.md), [`.completion`](../../modules/shell/zsh/completion.md), [`.aliases`](../../modules/shell/zsh/aliases.md), [`.autosuggestions`](../../modules/shell/zsh/autosuggestions.md), [`.syntax-highlighting`](../../modules/shell/zsh/syntax-highlighting.md) |
| Runtime and tools | [`runtime.mise`](../../modules/runtime/mise.md), [`cli.fzf`](../../modules/cli/fzf.md), [`cli.zoxide`](../../modules/cli/zoxide.md) |
| Prompt | [`prompt.starship`](../../modules/prompt/starship.md) |
| Editor and terminal | [`editor.vim`](../../modules/editor/vim.md), [`terminal.ghostty`](../../modules/terminal/ghostty.md) |
| Version control | [`vcs.git`](../../modules/vcs/git.md) |

## Before the first apply

Read the page of each module first. These points matter most:

- Apply replaces existing files at the listed targets and
  [keeps copies](../../cli/apply.md#copies-of-replaced-files) of the old files. Move
  the settings that you want to keep before you apply.
- Put the folders of `mise`, `fzf`, `zoxide`, and `starship` on `PATH` in
  `~/.zprofile`. Lines for `PATH` in the old `.zshrc` are lost, and each new shell
  would report the missing commands.
- Create `~/.config/mise/config.toml` if it does not exist.
- If the two Zsh plugins are outside the default share roots, export their real
  folders in `DOTFILES_SHARE_ROOTS`, separated by `:`. Links into other folders
  are not accepted, as the
  [syntax highlighting page](../../modules/shell/zsh/syntax-highlighting.md#prerequisites-and-managed-configuration)
  explains. Put the line in `~/.zprofile`, because later plans need it too.
- Every listed tool must be installed. To leave one out, select the other modules
  and save them as your own profile with
  [`profile save`](../../cli/profile/save.md).

## If you already use this profile

The first version requested only `shell.zsh`, `shell.zsh.autosuggestions`, and
`vcs.git`.

- A selection that you stored with `config set --profile development.workstation`
  follows the new list. The next apply also replaces your `.vimrc`,
  `starship.toml`, and `config.ghostty`, and needs the new tools.
- A profile that you stored with `profile save` keeps its old modules.

To keep the earlier result, run
`./bin/dotfiles config set --profile personal.workstation --add vcs.git`.

## Resolved dependencies

Every dependency is already requested, so the resolved list equals the requested
list:

~~~text
shell.zsh
shell.zsh.history
shell.zsh.completion
shell.zsh.aliases
shell.zsh.autosuggestions
shell.zsh.syntax-highlighting
runtime.mise
cli.fzf
cli.zoxide
prompt.starship
editor.vim
terminal.ghostty
vcs.git
~~~

## Optional additions and conflicts

Add `--add shell.zsh.local` to source your own
[`~/.config/zsh/local.zsh`](../../modules/shell/zsh/local.md). For the smaller
first version of this profile, use `--profile personal.workstation --add vcs.git`.

## Selection and planning

~~~console
./bin/dotfiles profile show development.workstation
./bin/dotfiles resolve --profile development.workstation --platform macos
./bin/dotfiles prerequisite check --profile development.workstation --platform macos
./bin/dotfiles plan --profile development.workstation --platform macos
./bin/dotfiles apply --profile development.workstation --platform macos
~~~

The plan covers exactly these targets, or reports `No changes.`:

~~~text
.config/ghostty/config.ghostty
.config/git/dotfiles-baseline.inc
.config/mise/conf.d/dotfiles.toml
.config/starship.toml
.config/zsh/aliases.zsh
.config/zsh/autosuggestions.zsh
.config/zsh/completion.zsh
.config/zsh/history.zsh
.vimrc
.zshrc
~~~

A missing tool fails the prerequisite check before any plan or change.

## Managed targets and apply behavior

After you confirm, apply replaces existing files with the freshly rendered ones, so
review the plan first. Files from modules you no longer select stay in place, as
with every other apply.

Git activation takes one explicit step that Dotfiles never performs. Add this
entry once to a Git configuration file that you own:

~~~gitconfig
[include]
    path = ~/.config/git/dotfiles-baseline.inc
~~~

Git loads the include in place, so settings below it and repository settings can
take precedence. The path is relative to your home directory even with an
alternate XDG directory. The profile never changes global Git files, identity,
signing, or credentials. See the [Git module](../../modules/vcs/git.md) for
verification and retention.

## Security, privacy, and connectivity

Released commands invoke no provider, prerequisite, network access, or privilege
escalation. Presence checks inspect executable and artifact metadata only and
never install the named tools, including Git.

## Verification and recovery

Run `catalog validate`, `profile show`, `resolve`, `prerequisite check`, and
`plan`. If apply stops, correct the reported failure and rerun; completed files
remain and converged targets disappear from the next plan. No rollback or
removal exists.

## Tests and known limitations

The exact module list, resolution, all targets, the order in `.zshrc`, a missing
tool with no change, and idempotency are covered with placeholder tools.
Debian-family Linux is not supported by this profile.

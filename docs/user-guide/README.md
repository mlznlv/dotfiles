# User guide

This guide shows the shortest path from cloning the repository to previewing
and applying an explicit dotfiles composition. For exact syntax, use the
[command guide](../cli/README.md).

> [!IMPORTANT]
> The current release can inspect, validate, and resolve catalog data, check
> selected command/artifact prerequisites, plan selected target changes, and
> explicitly apply those selected home files through Chezmoi. It can also save
> local profile or module intent, present the exact effective selection, and
> diagnose narrow local-selection health without applying it. It cannot
> install packages.
>
> The production catalog exposes the minimal shell composition. Prerequisite
> identifiers use schema 1. Command and artifact presence checks are available, and
> application checks are available on macOS. Apply manages configuration only and
> never installs software.

## Before you start

You need:

- macOS or Debian-family Linux, including Debian, Ubuntu, or Kali.
- Bash.
- [Chezmoi](https://www.chezmoi.io/) for catalog commands.
- A local copy of this repository.

The CLI does not need root privileges or network access. Help and version work
without chezmoi.

~~~console
git clone https://github.com/mlznlv/dotfiles.git
cd dotfiles
./bin/dotfiles help
~~~

There is no software installation or bootstrap command. Run the CLI directly
from the repository root.

Use `./bin/dotfiles apply`, not plain `chezmoi apply`. Do not use the repository
root or `home/` as a chezmoi source directory. If chezmoi already uses this clone
as its source, plain chezmoi commands manage no files.

Earlier versions did not have this guard. If you ran plain `chezmoi apply` with
one of them, repository files such as `bin`, `docs`, and `CLAUDE.md` can still be
in your home directory. Nothing removes them automatically. Run `git ls-files` in
the clone to see which paths to look for, and check each file before you delete
it.

## Five-minute check

Confirm the version and validate the catalog:

~~~console
$ ./bin/dotfiles version
dotfiles 0.1.0-dev
$ ./bin/dotfiles catalog validate
catalog valid: 14 modules, 4 profiles
~~~

The counts cover every released module and curated profile. The profiles are
`shell.minimal`, the macOS-only `personal.workstation` and
`development.workstation`, and `development.remote` for Debian-family hosts. Run
`module list --all` to see the modules.

## Discover what is available

A **module** is one capability, such as a shell or prompt. A **profile** is a
named set of modules.

List entries compatible with the current machine:

~~~console
./bin/dotfiles module list
./bin/dotfiles profile list
~~~

List every entry without platform filtering:

~~~console
./bin/dotfiles module list --all
./bin/dotfiles profile list --all
~~~

Each row contains an identifier, name, and summary.

Inspect one released identifier with `show`:

~~~console
./bin/dotfiles module show shell.zsh.autosuggestions
./bin/dotfiles profile show shell.minimal
~~~

These identifiers are released and can be inspected directly. On macOS you can
also inspect macOS-only modules such as `editor.vim`, and the profiles
`personal.workstation` and `development.workstation`. For a headless
Debian-family host, see [`development.remote`](../profiles/development/remote.md).

## Preview a composition

The `resolve` command expands dependencies, removes duplicates, checks platform
support, and rejects conflicts. It prints one module identifier per line and
does not save or apply the result.

### Start from a profile

~~~console
$ ./bin/dotfiles resolve --profile shell.minimal --platform debian
shell.zsh
shell.zsh.autosuggestions
prompt.starship
~~~

### Build a custom composition

~~~console
./bin/dotfiles resolve \
    --modules shell.zsh.autosuggestions,prompt.starship \
    --platform macos
shell.zsh
shell.zsh.autosuggestions
prompt.starship
~~~

`shell.zsh` appears automatically because autosuggestions depends on it.

On macOS, the workstation profiles add explicit choices. For example:

~~~console
$ ./bin/dotfiles resolve --profile development.workstation --platform macos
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

`personal.workstation` resolves only to `shell.zsh` and
`shell.zsh.autosuggestions`. The `vcs.git` fragment
takes effect only after you add the include described in the
[Git module page](../modules/vcs/git.md); Dotfiles never edits your Git files.

### Add modules to a base

Use `--add` with either a profile or a custom base:

~~~console
$ ./bin/dotfiles resolve \
    --profile shell.minimal \
    --add terminal.ghostty \
    --platform macos
~~~

The examples in this section are runnable. `terminal.ghostty` supports only macOS.

## Preview another platform

Without `--platform`, the CLI detects macOS or Debian-family Linux. Override it
when checking compatibility for another machine:

~~~console
./bin/dotfiles module list --platform debian
./bin/dotfiles profile list --platform macos
~~~

Accepted values are `macos` and `debian`. The `debian` value covers Debian,
Ubuntu, Kali, and other supported Debian-family distributions.

## Check prerequisites

Check the resolved profile without installing or configuring anything:

~~~console
./bin/dotfiles prerequisite check --profile shell.minimal --platform debian
~~~

The command reports every declared command and artifact as `present` or
`missing`. Missing items must be provided outside this project. Artifact root
paths below HOME are abbreviated as `$HOME`; no provider is inferred.

## Plan selected configuration

Preview only targets owned by the resolved composition:

~~~console
$ ./bin/dotfiles plan --modules shell.zsh --platform debian
Prerequisites: satisfied
Plan: 1 configuration change for debian

1. create shell.zsh chezmoi:target:.zshrc
   source: home/dot_zshrc.tmpl
   network: no; privilege: none
~~~

Your result may say `update` or `No changes.` depending on the current selected
target. Planning writes nothing to HOME and never prints raw destination
contents. It requires a literal absolute HOME directory and fails closed on an
unsafe selected path or unexpected Chezmoi result.

## Apply selected configuration

Use the same explicit selection to recompute, review, confirm, and apply only
its changed targets:

~~~console
$ ./bin/dotfiles apply --modules shell.zsh --platform debian
Prerequisites: satisfied
Plan: 1 configuration change for debian

1. create shell.zsh chezmoi:target:.zshrc
   source: home/dot_zshrc.tmpl
   network: no; privilege: none

Software installation: none

Apply this configuration? Type yes to continue:
~~~

Type exactly `yes` to continue. Any other answer or EOF cancels without CLI
mutation. For redirected or automated input, use explicit `--yes`; the command
still prints and independently recomputes the complete current plan before
mutation.

Apply invokes Chezmoi once for each changed selected target, verifies the
written bytes, and stops at the first failure. A second identical apply prints
exactly `No changes.` without prompting. Omitted module files are not inspected,
reported, removed, or cleaned.

### Recover a replaced file

A plan step marked `update` replaces an existing file. Before the first
replacement, apply copies the current bytes of all these files and reports where:

~~~text
Preserved: 1 file in $HOME/.config/dotfiles/replaced/20260102T030405Z.a1B2c3
~~~

The directory contains each file under its path relative to HOME. The root is
`$XDG_CONFIG_HOME` when that variable is set. To compare a copy, and then to put
it back, use the reported directory:

~~~console
run="$HOME/.config/dotfiles/replaced/20260102T030405Z.a1B2c3"
diff "$run/.zshrc" ~/.zshrc
cp "$run/.zshrc" ~/.zshrc
~~~

The next apply of the same selection replaces the file again and makes a new
copy. To keep a setting, move it to a file that Dotfiles does not manage, such as
the include of [`shell.zsh.local`](../modules/shell/zsh/local.md).

Copies are readable only by you, but they can contain secrets from the old files.
Apply never deletes them. List the runs, then keep the newest ones and delete the
rest:

~~~console
$ ./bin/dotfiles backup list
Preserved copies in $HOME/.config/dotfiles/replaced, newest first:
  20260102T030405Z.a1B2c3  2026-01-02 03:04:05 UTC  1 file, 912 bytes
$ ./bin/dotfiles backup prune --keep 1
Nothing to delete: 1 run, keeping the newest 1.
~~~

`backup prune` shows the runs that it will delete and asks for `yes`. It deletes
only valid run directories, and counts and leaves alone anything else in that
directory. You can still remove a run by hand with `rm -r`. See
[backup prune](../cli/backup/prune.md).

Copies have mode `0600`, not the mode of the old file. Do not edit a target while
apply runs: an edit immediately before the write can be replaced without a copy.
If apply cannot make the copies, it changes nothing. See
[apply](../cli/apply.md#copies-of-replaced-files) for the storage requirements.

## Save local selection

For a guided workflow, start with terminal stdin and choose from the compatible
released identifiers:

~~~console
$ ./bin/dotfiles config interactive --platform debian
Available profiles for debian:
  development.remote
  shell.minimal
Available modules for debian:
  prompt.starship
  shell.zsh
  shell.zsh.autosuggestions
  vcs.git
Base type (profile or modules):
profile
Profile ID:
shell.minimal
Additional module IDs (comma-separated, empty for none):

Proposed local selection:
Base: profile shell.minimal
Additional modules: none
Resolved modules for debian:
  shell.zsh
  shell.zsh.autosuggestions
  prompt.starship
Save this local selection? Type yes to continue:
yes
Local selection saved.
Managed home configuration: unchanged.
~~~

Enter exact identifiers and exact lowercase `yes`; the command does not trim,
guess, interpret quoting, or reprompt. Any other confirmation answer cancels
without changing local state. Piped, redirected, or closed stdin is refused
before inventory or state access. See
[config interactive](../cli/config/interactive.md) for the literal input,
terminal, cancellation, and no-change contracts.

For scripts or users who already know the identifiers, save the exact profile
or ordered module intent with flags:

~~~console
$ ./bin/dotfiles config set --profile shell.minimal --platform debian
Proposed local selection:
Base: profile shell.minimal
Additional modules: none
Resolved modules for debian:
  shell.zsh
  shell.zsh.autosuggestions
  prompt.starship
Local selection saved.
Managed home configuration: unchanged.
~~~

The config commands save only the profile or module choice and optional
additions in canonical schema-1 TOML. Saving never checks prerequisites, plans,
applies, installs, repairs, or changes managed home configuration. Both forms
use the same validator, proposal, canonical bytes, and hardened state writer.
See [config set](../cli/config/set.md) for explicit module syntax, local path
rules, recovery, and concurrency limits.

Use the saved intent without repeating its base:

~~~console
./bin/dotfiles resolve --platform debian
./bin/dotfiles config inspect --platform debian
./bin/dotfiles config doctor --platform debian
./bin/dotfiles prerequisite check --platform debian
./bin/dotfiles plan --platform debian
./bin/dotfiles apply --platform debian
~~~

Resolve, inspect, prerequisite check, plan, and apply strictly reload and
freshly validate state when no explicit base is present. Passing `--profile`
or `--modules` bypasses local state for those commands. An `--add` with no
explicit base follows saved additions for that invocation only. Doctor always
validates saved state. Saving is never apply approval: apply still prints the
complete plan, requires exact confirmation, reloads state, and recomputes
before mutation.

`config inspect` prints only the effective source, requested base and
additions, and fresh deterministic module order. An explicit base bypasses
local state; an omitted base loads it; an invocation `--add` remains
transient. See [config inspect](../cli/config/inspect.md) for the exact output.

`config doctor` always checks the standard saved selection. It validates only
safe storage, canonical schema 1, a stable read, and current-platform
composition, then prints three healthy lines. It does not repair state or
check software, artifacts, render, plan, Chezmoi, cache, or managed HOME. See
[config doctor](../cli/config/doctor.md) for recovery and exact scope.

## Understand failures

The CLI stops without partial output when a composition is invalid. Common
causes include:

- An unknown module or profile identifier.
- A module that does not support the selected platform.
- Conflicting modules or two modules in one exclusive group.
- Missing dependencies or a dependency cycle.
- Invalid catalog data.
- A missing selected prerequisite or unsafe destination target.
- A failed or malformed selected-target comparison.
- State or prerequisite drift after confirmation.
- A Chezmoi apply or post-target verification failure.

Invalid syntax points back to help:

~~~console
$ ./bin/dotfiles config doctor --yes
error: unknown config doctor option
Run dotfiles help for usage.
~~~

Exit codes are stable and documented in the
[command guide](../cli/README.md#exit-codes).

If apply reports a partial result, completed targets remain in place. Correct
the failed prerequisite or target and rerun `plan` or `apply`. The retry builds
a new plan from current state, skips already converged targets, and does not
roll back or replay the earlier plan.

## Safety and current boundaries

Available commands do not:

- Install, remove, or upgrade packages.
- Save a reusable plan or apply merely because a selection was saved.
- Invoke Homebrew, mise, or another provider.
- Open or invoke declared prerequisites.
- Display destination contents or machine identity, or inspect unselected home
  targets.
- Request elevated privileges.
- Remove, prune, clean, or roll back configuration.

Only `apply` writes managed home configuration, and only after printing and
recomputing the selected plan with exact intent. It also writes the copies of
replaced files. `config set` and
`config interactive` write only the CLI-owned active-selection file and
necessary owned configuration directories. Selection consumers read that file
strictly and never rewrite it. `config inspect` and `config doctor` are also
strictly read-only; doctor is not a generalized system-health or repair
command. Sharing and repair commands remain planned. Software installation is
outside the product boundary. Generated-cache reset remains deferred because
no persistent cache consumer exists. Follow delivery in the
[roadmap](../roadmap.md).

## Command reference

Every released and planned command is listed in the
[command guide](../cli/README.md).

# Remote development

- Status: Available for discovery, resolution, prerequisite checking,
  configuration planning, and selected apply
- Intended targets: headless development hosts
- Supported platforms: Debian-family Linux
- Documentation owner: repository maintainer

## Intent and expected result

`development.remote` gives the human account on a headless development host the
shared Git baseline: new repositories start on the branch `main`. Apply writes one
file, `~/.config/git/dotfiles-baseline.inc`. The setting takes effect after you or
your provisioning system [add the include](#activation).

This profile follows
[ADR 0016](../../adr/0016-define-remote-development-host-contract.md).

## What stays outside this repository

Your provisioning system, or you by hand, provide everything else:

- **Machine:** the VM or container, storage, network, users, groups, and services.
- **Software:** operating system packages, Git, Chezmoi, and the Dotfiles checkout.
- **Remote access:** the SSH server and client, keys, firewall, and Tailscale.

Run Dotfiles as the human account that it configures. Do not apply the profile to
a service account or an account for automated jobs. It needs no privilege
escalation and never writes to another account's home directory.

## Requested modules

- [`vcs.git`](../../modules/vcs/git.md) sets the default branch for new
  repositories.

## Resolved dependencies

`vcs.git` has no dependencies, so the resolved list equals the requested list:

~~~text
vcs.git
~~~

## Optional additions and conflicts

The profile has no conflicts. It leaves out `shell.zsh`,
`shell.zsh.autosuggestions`, and `prompt.starship`, because no review has shown yet
that they meet the headless rules. A test fails if a remote profile reaches one of
them. You can still add them yourself with `--add`.

## Selection and planning

These commands need no terminal, except `apply` without `--yes`:

~~~console
./bin/dotfiles profile show development.remote
./bin/dotfiles resolve --profile development.remote --platform debian
./bin/dotfiles prerequisite check --profile development.remote --platform debian
./bin/dotfiles plan --profile development.remote --platform debian
./bin/dotfiles apply --profile development.remote --platform debian --yes
~~~

Review the plan first, because `--yes` accepts the plan that the same command
prints. Without a terminal and without `--yes`, apply stops with status 2 when
there is something to change.

The plan covers only `.config/git/dotfiles-baseline.inc`, or reports `No changes.`
If Git is missing, `plan` and `apply` stop with status 5 before any change. On
macOS, the profile is rejected with status 3:

~~~console
$ ./bin/dotfiles resolve --profile development.remote --platform macos
error: profile development.remote does not support platform macos
~~~

## Activation

Add this entry once to a Git configuration file that you own:

~~~gitconfig
[include]
    path = ~/.config/git/dotfiles-baseline.inc
~~~

Dotfiles never changes your global Git files, identity, signing, or credentials.

## Compatibility matrix

Debian, Ubuntu, and Kali share the `debian` platform. The matrix uses three states:

- `evidenced`: a run on a guest of this member is recorded.
- `declared`: the catalog data allows it, but no run is recorded.
- `unevidenced`: neither is true.

| Member | State | Recorded guest run |
| --- | --- | --- |
| Ubuntu Server 24.04 LTS on amd64 (evidence target) | `declared` | None |
| Debian | `declared` | None |
| Kali | `declared` | None |

Repository checks run with `--platform debian` on hosted runners. They are not guest
runs and do not make a member `evidenced`. That needs the isolated guest run that
[ADR 0016](../../adr/0016-define-remote-development-host-contract.md#verification)
describes, recorded without a hostname, address, account name, or key material.

## Security, privacy, and connectivity

The profile manages one static file that only Git reads. Nothing in it runs or
prints output at login or in a remote command, and it is not a
[connectivity-sensitive target](../../adr/0016-define-remote-development-host-contract.md#connectivity-safety).
The platform comes from `/etc/os-release` or `--platform`, never from the name of
the machine.

## Verification and recovery

After apply, run `plan` again. It reports `No changes.` The
[Git module page](../../modules/vcs/git.md#activation) shows how to check which file
supplies the setting.

If apply stops, correct the reported failure and rerun it. To stop using the
setting, remove the include. Deselecting the profile leaves the file in place.

## Tests and known limitations

The exact module list, resolution on `debian`, rejection on `macos`, the plan,
apply without a terminal, a repeated apply, missing Git, and the headless rule are
covered with a disposable home. No run on a real remote guest is recorded yet.

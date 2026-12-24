# ADR 0016: Define the remote development host contract

- Status: Proposed
- Date: 2026-12-11
- Supersedes: None
- Superseded by: None

## Context

Phase 7 plans configuration for headless Debian-family guests. The catalog
already supports a `debian` platform, and `detect_platform` maps Debian, Ubuntu,
and Kali to it from `/etc/os-release`. Three released modules already declare
`debian`: `shell.zsh`, `shell.zsh.autosuggestions`, and `prompt.starship`. So
does the `shell.minimal` profile. The Phase 6 slice in [ADR 0015](0015-define-macos-workstation-profiles.md) left
`vcs.git` open for another platform.

The first-party Homelab development runner is the reference consumer. This ADR
uses it only as sanitized requirement evidence. The evidence was reviewed from
the private provisioning configuration of an existing guest. It shows what
provisioning defines, not the result of a Dotfiles run on that guest:

- The guest is an Ubuntu Server 24.04 LTS cloud-init VM. It is headless and
  reached over SSH with public-key login.
- Provisioning installs the machine baseline, including a pinned toolchain and
  Git, and owns users, services, SSH daemon drop-ins, `sudoers`, and Docker.
- Automated jobs run in a service account without SSH access.
- Provisioning defines a separate human account.
- Provisioning supplies Chezmoi and a Dotfiles checkout only to automated jobs,
  not to the human account.

Three conclusions follow. Agent jobs need no Dotfiles configuration, and their
accounts must not receive any. The only reusable per-user need identified is
the Git baseline for a human account. A mistake in a login or
access-control file can refuse the next connection to a host that has no local
console.

This ADR follows the [configuration-only contract](0007-define-configuration-only-modules.md),
the [catalog contract](../catalog.md), and the [profile contract](../profiles/README.md).

## Decision

### Ownership boundary

| Concern | Owner |
| --- | --- |
| VM or LXC lifecycle, OS packages, users and groups, `sudoers`, services, SSH daemon, firewall, Tailscale daemon and identity, Docker, storage, network | External provisioning |
| Installing Chezmoi and the Dotfiles checkout on the guest | External provisioning |
| Agent accounts, agent logins, credentials, repository allowlists, prompts, worktrees, job queues, tokens | Private runtime, never Dotfiles |
| Selected per-user files below the home of the account that runs Dotfiles | Dotfiles through Chezmoi |

Dotfiles runs as the human account it configures. It never needs privilege
escalation, never writes another account's home, and is never applied to a
service or agent account. It manages no agent-specific configuration. The
only agent-related requirement it states is generic: nothing it manages may
need a terminal, prompt, or print output when a shell starts non-interactively.

### Candidate disposition

| Candidate | Decision |
| --- | --- |
| Git baseline | Selected. Qualify the existing `vcs.git` for `debian` unchanged. |
| OpenSSH server | Rejected. The daemon configuration is system-level and provisioning owns it. |
| OpenSSH client | Deferred. A future module may own one fragment below `~/.ssh/config.d` only if a user-owned include activates it. It never owns `~/.ssh/config`, keys, `known_hosts`, or `authorized_keys`, and contains no endpoints or identities. It also needs the ADR required by [Connectivity safety](#connectivity-safety). |
| Tailscale | Rejected. Its state, identity, and daemon are machine-level, and the client has no reusable per-user file. |
| tmux | Deferred. It is optional for human troubleshooting. It becomes a standalone module under [ADR 0014](0014-allow-standalone-optional-tool-modules.md) once a shared setting has a use case and a fixture. |
| Shell: `prompt.starship`, `shell.zsh`, and every `shell.zsh.*` module | Deferred. Zsh is not the login shell of the human account. `shell.zsh` also replaces `~/.zshrc`, and no reusable need is shown. Dotfiles manages no Bash startup file. |
| Other Phase 6 modules: `cli.fzf`, `cli.zoxide`, `runtime.mise`, `editor.vim`, and `terminal.ghostty` | Deferred. They stay macOS-only, because no reusable need on a remote host is shown. |
| Operations and containers | Rejected for now. Docker access is root-equivalent, daemon configuration is provisioning, and per-user Docker configuration holds registry credentials. |
| Agent-friendly configuration | None. No Claude or Codex policy, and no module for non-interactive tools beyond the generic rule above. |

Rejected means that no module is permitted until a later ADR supersedes this
decision. Deferred means a focused issue may propose it with evidence.

### Existing Debian-family modules

`shell.zsh` owns `~/.zshrc`, which only interactive Zsh reads. With
`prompt.starship` selected it runs `starship init` there. Remote command
execution and authentication never read that file. These modules also predate
this contract and are documented and released for `debian`.

Decision: keep the remote contract strict for remote profiles and leave the
released modules as they are.

- `development.remote`, and any later remote or server profile, must not
  request `shell.zsh`, `shell.zsh.autosuggestions`, or `prompt.starship` until
  a module-level review shows they meet the headless rule above. Issue #53 adds
  a profile test for this.
- The three modules remain available for explicit selection and in
  `shell.minimal`. Their `.zshrc` and `~/.config` targets are not
  connectivity-sensitive, so the guard accepts them.
- Removing `debian` from them would change released behavior, tests, and
  documentation outside this ADR. Such a change needs a separate issue and is
  not part of #52.

### Initial selection

| Item | Change |
| --- | --- |
| `vcs.git` | Add `debian` to `platforms` and `prerequisites.debian.commands = ["git"]`. The manifest id, owned fragment, and documentation page stay the same, and the rendered bytes are identical on both platforms. |
| `development.remote` | A new profile with `platforms = ["debian"]` and `modules = ["vcs.git"]`, documented at `docs/profiles/development/remote.md`. |
| `server.general` | Deferred. A profile that repeats the same module list adds no information. It is added when a module with a demonstrated server-only need is accepted. |

There is no remote-only module in the first slice. The runner baseline lets
agent jobs run without Dotfiles, and no further reusable need is demonstrated.
Activation follows ADR 0015. The user or provisioning adds the one-line Git
include, and Dotfiles changes no global Git file.

### Platforms

`debian` is the only family key. Debian, Ubuntu, and Kali share it, and the
platform is detected from `ID` and `ID_LIKE` in `/etc/os-release` or passed
explicitly with `--platform`. Hostnames, `/etc/hostname`, and `uname -n` never
select a platform or a behavior.

A difference between family members must be explicit data. Either it is a
`prerequisites.debian` value that holds for the whole family, or a later ADR
adds a platform name to the validated set. Nothing in the first slice differs
by member.

Ubuntu Server 24.04 LTS on amd64 is the evidence target. The compatibility
matrix in the profile page uses three states. `evidenced` means a recorded run.
`declared` means the data allows it. `unevidenced` means neither. Every member
starts as `declared`. A member becomes `evidenced` only after the isolated guest
run below, or a recorded run on a disposable guest of that member.

### Headless and remote sessions

Every `debian` module and profile must satisfy these rules.

- `resolve`, `plan`, and `prerequisite check` need no terminal.
- Apply runs non-interactively with `--yes` for the plan the same command
  prints. Without a terminal and without `--yes`, it exits 2.
- A module requested by a remote profile manages only static configuration.
  Nothing it owns runs at authentication, in a non-interactive remote command,
  or in a login shell's startup files, and nothing it owns prints output or
  reads a terminal there.
- An interrupted apply follows the existing handled signal behavior.

### Connectivity safety

A **connectivity-sensitive target** is one that is read when a user logs in or
runs a remote command, or that grants access. These rendered home targets
qualify:

- `.ssh` and everything below it
- `.profile`, `.bash_profile`, `.bash_login`, `.bash_logout`, `.bashrc`
- `.zshenv`, `.zprofile`, `.zlogin`, `.zlogout`, `.login`, `.cshrc`, `.tcshrc`
- `.k5login`, `.rhosts`, `.shosts`
- `.pam_environment`, `.gnupg`
- `.config/systemd`, `.config/environment.d`, `.local/share/systemd/user`

No module that supports `debian` may own any of them, an ancestor directory of
one (including the home directory itself), or a path below one, in the initial selection
or later, unless an ADR that supersedes this section accepts them. That ADR
must define:

- a catalog-visible declaration of the target, made before the first release
  within schema 1;
- a preview that names the exact targets before any change;
- a separate acknowledgement that `--yes` does not imply;
- the recovery expectation below.

`scripts/check-remote-host-contract.sh` enforces this rule on the resolved
catalog records, so manifest formatting cannot hide a claim. It fails closed
when chezmoi, the record template, or the modules are missing.

Recovery expectations for the operator follow. The first slice writes one Git
fragment, so none of them is lockout-relevant today.

- Hold a second authenticated session, or console access, before any apply
  that touches a connectivity-sensitive target.
- To roll back, first deselect the module, because the next apply would
  otherwise write the file again. Deselecting a module retains its target under
  the existing apply behavior, so then undo the change by hand:
  - If apply created the file, remove it.
  - If apply replaced the file, copy the preserved version back and restore the
    required mode, because [ADR 0022](0022-preserve-replaced-files-on-apply.md)
    keeps only the bytes. The user guide shows how to
    [recover a replaced file](../user-guide/README.md#recover-a-replaced-file).
- SSH daemon, firewall, and Tailscale changes stay outside Dotfiles and carry
  provisioning's own preview and recovery.

### Verification

Acceptance of the implementation needs two tiers of evidence.

1. **Repository checks.** They run on Ubuntu and macOS in CI and use a
   disposable home. They cover these:
   - `development.remote` resolves on `debian` and is rejected on `macos`, and
     `vcs.git` resolves on both.
   - A missing `git` exits 5 before any change, without running the tool.
   - Apply with no terminal and `--yes` writes exactly the Git fragment, and a
     second plan reports no changes.
   - The `debian` fragment is byte-identical to the macOS one.
   - `git init` with the include creates `main`, a later local setting
     overrides it, and the user-owned files are unchanged.
   - Platform detection uses a fixture `os-release` for Debian, Ubuntu, and
     Kali, and no change of hostname affects it.
   - The connectivity guard rejects each protected target on a `debian` module.
2. **Isolated guest.** After provisioning, run the same plan, non-interactive
   apply, and repeat plan on the guest through a non-terminal SSH command. Record
   only the OS identifier and version, the Git and Chezmoi versions, the
   commands, their exit statuses, and the list of changed files. The record
   contains no hostname, address, account name, or key material. It is required
   before the profile is declared evidenced, not before this ADR is accepted.

### Implementation split

Issue #52 qualifies `vcs.git` for `debian`, updates its page, and adds the
repository checks above. Issue #53 adds `development.remote`, its page, and the
compatibility matrix. Neither needs a further architecture decision. Optional
follow-ups, each needing a demonstrated need and a fixture, are tmux, the SSH
client fragment, and `server.general`. The SSH client fragment also needs the
ADR required by [Connectivity safety](#connectivity-safety).

### External dependency

The human account needs Chezmoi and its own Dotfiles checkout before any apply.
Copies that serve automated jobs do not meet this need. Provisioning must supply
both. If the owner installs them by hand, that is a manual provisioning step
outside Dotfiles.

## Consequences

The remote contract is small. Dotfiles configures the human account only,
and agent jobs are unaffected. Linux reuses the Git module instead of cloning
it, so a change to the fragment reaches both platforms. The first profile has a
single module, which keeps the name available for later reusable additions.

The guard and its tests add one more check to the repository gate. A future
module that needs a login file, SSH client fragment, or user unit requires a new
ADR, and the guard keeps that from happening by accident. The ADR does not
change schema 1 or the CLI. It also does not promise that Debian or Kali is
validated.

The Phase 7 roadmap deliverables for OpenSSH, Tailscale, shell, operations, and
container modules remain unmet by design, and the roadmap records that.

## Alternatives considered

- **Ship the full roadmap candidate list.** OpenSSH, Tailscale, tmux, Zsh, and
  container modules would each need prerequisites and tests with no
  demonstrated reuse. Several would cross into provisioning ownership.
- **Manage SSH server or client configuration directly.** Managing
  `sshd_config`, `authorized_keys`, or `~/.ssh/config` can lock out the only
  access path and carries endpoints or identities.
- **Add a Kali platform now.** No Kali-specific difference exists. A second key
  would duplicate data and add an inference surface.
- **Configure agent accounts.** Those accounts have no SSH access and belong to
  the private runtime. Managing them would encode agent policy in this repository.
- **Clone the Git module for Linux.** A separate module would own the same
  fragment under two identifiers and violate single ownership.

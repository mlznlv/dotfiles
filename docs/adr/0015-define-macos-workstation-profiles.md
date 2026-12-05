# ADR 0015: Define macOS workstation profiles

- Status: Proposed
- Date: 2026-12-05
- Supersedes: None
- Superseded by: None

## Context

Phase 5 delivered local saved profiles and portable transfer under
[ADR 0013](0013-define-saved-and-portable-profiles.md). The first Phase 6
slice needs two explicit macOS workstation profiles with a shared shell
baseline. The reference workstation has Git and Ghostty. Git offers a
reusable setting for new repositories. Ghostty supplies usable defaults
and already has a local configuration mechanism.

This proposal follows the existing [configuration-only contract](0007-define-configuration-only-modules.md)
and the [profile contract](../profiles/README.md). Its implementation depends
on acceptance of this ADR.

## Decision

The initial profiles explicitly request the following modules.

| Profile | Purpose | Requested modules |
| --- | --- | --- |
| `personal.workstation` | Interactive Zsh with command suggestions | `shell.zsh`, `shell.zsh.autosuggestions` |
| `development.workstation` | The shared shell and a Git baseline | `shell.zsh`, `shell.zsh.autosuggestions`, `vcs.git` |

Both profiles and `vcs.git` declare `macos`. The existing `shell.minimal`
profile offers autosuggestions and Starship. Users select
profiles, add available modules explicitly, or save a local composition.
Git installs and upgrades belong to the external package manager or
provisioning system. The `vcs.git` module declares `git` as a static macOS
command prerequisite, with empty dependency, conflict, and exclusive-group
fields. Zsh and the autosuggestions artifact follow their existing static
prerequisites. Phase 7 may qualify the Git module for another platform.

### File ownership and activation

| Owner | Chezmoi source | Rendered target |
| --- | --- | --- |
| `shell.zsh` | `home/dot_zshrc.tmpl` | `~/.zshrc` |
| `shell.zsh.autosuggestions` | `home/dot_config/zsh/autosuggestions.zsh` | `~/.config/zsh/autosuggestions.zsh` |
| `vcs.git` | `home/dot_config/git/dotfiles-baseline.inc` | `~/.config/git/dotfiles-baseline.inc` |

The Git fragment contains one setting for new repositories. Git 2.28 supports this
setting. Static validation checks that Git is present, and implementation
tests record the version they exercise. [Git 2.28 configuration reference](https://git-scm.com/docs/git-config/2.28.0)

~~~gitconfig
[init]
    defaultBranch = main
~~~

The user or the provisioning system connects the fragment once by adding
this entry to a user-owned Git configuration file.

~~~gitconfig
[include]
    path = ~/.config/git/dotfiles-baseline.inc
~~~

The fragment is located relative to home even when Git reads configuration
from an alternate XDG directory. Git loads the include in place. Settings
below it and settings in a repository can take precedence. Global Git files,
identity, signing, credentials, private includes, hostnames, and paths
specific to a machine stay under user or provisioning ownership. [Git configuration files](https://git-scm.com/docs/git-config#_files) and [include order](https://git-scm.com/docs/git-config#_includes).

### Implementation and evidence

Issue #50 implements this slice after this ADR is accepted. It adds
`vcs/git.toml` to the module catalog, the owned source, the two curated
profiles, matching pages, and focused fixtures. Existing resolver, planner,
and apply entrypoints provide the workflow.

Use a disposable home on macOS and record the versions of Git and Chezmoi.

- Resolve both requested module lists exactly and check that `vcs.git` also
  resolves on its own. Check platform and ownership failures.
- Plan and apply both profiles to their listed targets. Verify that standalone
  Git selection plans only the fragment and that repeat plans report no changes.
- Test Git activation from a fixture user-owned file. Check `git init` on a
  new repository, a later local override, and a custom XDG directory.
  Verify the option source with `git config --includes --show-origin` and
  compare the user-owned files before and after Dotfiles apply.
- Verify that missing Git fails prerequisite validation without invoking the
  tool or changing home configuration. Preserve existing `shell.minimal`
  resolution and render behavior.

As design evidence, Git 2.56.1 created `main` in a disposable repository using
the proposed fragment and an alternate XDG directory. A later fixture setting
overrode the fragment. This records the Git behavior for the proposal. The
full Dotfiles workflow belongs to #50.

## Consequences

The two workstation roles share the shell and suggestion modules. The
developer role adds one Git configuration file. Each profile renders a
complete `.zshrc`. After confirmation, apply replaces an existing `.zshrc` with
that render. When moving from `shell.minimal`, add `prompt.starship` explicitly
to keep Starship activation.

Git activation takes one explicit local include. Deselecting the module follows
the existing apply retention behavior.
The retained fragment may stay effective until its local include is removed.

Evaluate Ghostty, editor, and runtime settings in separate increments when
there is a shared configuration need. Ghostty 1.4.0 was present on the
reference workstation. Its documented defaults support launching the terminal
with no configuration file. A shared Ghostty setting needs a use case and a
fixture. [Ghostty configuration](https://ghostty.org/docs/config)

## Alternatives considered

- **Manage the standard XDG Git file.** Git loads it automatically for the
  matching XDG root. The path can already hold user-owned configuration, and
  a different XDG root can bypass the managed file.
- **Manage the complete home Git configuration.** A single entrypoint would
  activate immediately and require ownership of user identity, credentials,
  and existing includes.
- **Start with a broad developer profile.** Adding Ghostty, editor, and runtime
  defaults immediately would expand the prerequisite set. The current
  evidence supports the shell and Git slice.

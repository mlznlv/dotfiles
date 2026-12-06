# Minimal shell

- Status: Available for discovery, resolution, prerequisite checking,
  internal read-only rendering, configuration planning, and selected apply
- Intended targets: minimal interactive shell environments
- Supported platforms: macOS and Debian-family Linux
- Documentation owner: repository maintainer

## Intent and expected result

`shell.minimal` is the first curated profile. It describes Zsh with interactive
autosuggestions and a Starship prompt without workstation or remote-access
capabilities. The composition can be previewed and explicitly applied without
installing any of its prerequisite software.

## Requested modules

- `shell.zsh` provides the primary interactive shell.
- `shell.zsh.autosuggestions` provides command suggestions.
- `prompt.starship` provides an independent cross-shell prompt.

## Resolved dependencies

Autosuggestions depends on `shell.zsh`, which the profile already requests.
Starship has no shell dependency. The deterministic result is:

~~~text
shell.zsh
shell.zsh.autosuggestions
prompt.starship
~~~

## Optional additions and conflicts

Users may add any released platform-compatible module that does not conflict or
share `shell.primary` or `prompt.primary`. The only released optional module is
the macOS-only `vcs.git`. The macOS workstation profiles are separate; moving
from this profile to one of them is described in the
[personal workstation](../personal/workstation.md) page. Remote-access and
security capabilities are outside this profile.

## Selection and planning

Discovery and resolution are available:

~~~console
./bin/dotfiles profile show shell.minimal
./bin/dotfiles resolve --profile shell.minimal --platform debian
./bin/dotfiles prerequisite check --profile shell.minimal --platform debian
./bin/dotfiles plan --profile shell.minimal --platform debian
./bin/dotfiles apply --profile shell.minimal --platform debian
~~~

Command and artifact prerequisite checks, read-only planning, and selected
apply are available. Application checks remain unavailable.

The internal ADR-0010 renderer selects exactly
`.zshrc`, `.config/zsh/autosuggestions.zsh`, and `.config/starship.toml`.
The Zsh-owned startup target activates autosuggestions from its validated
canonical artifact path and then Starship, without scanning stale fragments.
Rendering a smaller Zsh composition omits optional activation lines while
leaving old optional files untouched in isolated output. Planning compares
exactly these selected targets and reports the changed create/update subset in
target order, or `No changes.` Apply confirms, independently recomputes, and
verifies only that changed subset. No public render command is available.

## Security, privacy, and connectivity

Released commands invoke no providers, prerequisites, network access, or
privilege escalation. Presence checks inspect executable and artifact metadata
only and never install the named tools. Planning compares selected target state
without displaying destination contents. Apply writes only confirmed selected
targets through Chezmoi.

## Verification and recovery

Run `catalog validate`, `profile show`, `resolve`, and `plan` for either
supported platform. If apply stops, its report classifies all changed targets.
Correct the failure and rerun; completed files remain and already converged
targets disappear from the next plan. No rollback or removal exists.

## Tests and known limitations

Production discovery, show, macOS and Debian resolution, dependency ordering,
provider/prerequisite non-invocation, isolated presence fixtures, and
macOS/Ubuntu CI cover the profile. The complete target and activation matrix,
create/update/no-change plans, PTY confirmation, selected mutation, failure
reporting, privacy, cleanup, and idempotency are tested on both platform inputs.
Application checks, saving, and generalized recovery remain deferred.

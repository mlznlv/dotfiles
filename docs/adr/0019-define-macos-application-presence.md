# ADR 0019: Define macOS application presence

- Status: Accepted
- Date: 2026-12-15
- Supersedes: None
- Superseded by: None

## Context

[ADR 0007](0007-define-configuration-only-modules.md) allows application
prerequisites and asks for a generic presence check. It does not define one, so
every module with such a prerequisite fails closed. Ghostty needs the check: its
macOS application does not put a command on `PATH`.

The check must keep the existing limits. It may not start an application, use a
package manager or the network, or depend on how the user installed the
software.

## Decision

On `macos`, an application identifier is the name of the application folder,
including `.app`. An example is `Ghostty.app`. Catalog validation rejects a macOS
identifier without `.app` with status `3`. The other schema-1 identifier rules stay
unchanged, so a name with a space is not supported.

The checker looks in two fixed folders, in this order:

1. `$HOME/Applications`, when `HOME` is a valid absolute path.
2. `/Applications`

The application is present when `<folder>/<identifier>/Contents/Info.plist` is a
regular file. Every macOS application bundle has this file. Symbolic links are
followed, because the result is only present or missing and no path leaves the
check.

The checker reads metadata only. It never opens the file, starts the application,
asks Spotlight or Launch Services, or reports the version. The output names the
searched folders and abbreviates the home directory as `$HOME`.

Every application identifier on `debian` still stops the complete check with
status `4` before any result. A missing application behaves like a missing command: status `5`, the module and
identifier in the message, and no plan or change.

## Consequences

- Modules for macOS applications can declare a real prerequisite.
- The check is fast and gives the same result for every installation method that
  uses these folders.
- An application in another folder, or with a changed folder name, is reported
  as missing.
- A different application with the same folder name is reported as present. The
  check proves presence, not identity.
- `Visual Studio Code.app` contains spaces. A future `editor.vscode` module must
  declare the `code` command instead, or needs a new decision.
- Debian needs its own decision before a module can declare an application there.

## Alternatives considered

- **Bundle identifiers through Spotlight or Launch Services:** finds renamed and
  moved applications, but runs a system service, depends on its index, and also
  finds copies in the trash and on backup disks.
- **Bundle identifiers through `Info.plist`:** proves identity, but must open and
  parse files of every installed application.
- **The command inside the bundle:** needs a path with separators, which command
  identifiers forbid.
- **A module without a prerequisite:** works today, but writes configuration for
  software that may not exist, which ADR 0007 rules out.

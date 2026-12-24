# ADR 0023: List and prune preserved copies

- Status: Accepted
- Date: 2026-12-24
- Supersedes: None
- Superseded by: None

## Context

[ADR 0022](0022-preserve-replaced-files-on-apply.md) makes apply copy every file
that it replaces into a user-only run directory below the CLI state directory.
Its Retention section says: "The user removes old run directories by hand." Its
alternatives add that a command which lists and removes copies "needs its own
decision". Copies accumulate, and an old file can contain private content. Manual
deletion requires the user to find the directory and check each path.

[ADR 0006](0006-define-phase-3-execution-contract.md) and
[ADR 0007](0007-define-configuration-only-modules.md) exclude removal, pruning,
and cleanup of configuration and software.
[ADR 0011](0011-define-local-configuration-workflow.md) defines the CLI-owned
state directory.

## Decision

Two commands list and remove runs of copies:

~~~text
dotfiles backup list
dotfiles backup prune --keep <n> [--yes]
~~~

### Storage and valid runs

Both commands use the directory from ADR 0022,
`<root>/dotfiles/replaced`, where `<root>` is `$XDG_CONFIG_HOME`, or
`$HOME/.config` when that variable is unset or empty. They create nothing. When
the root, `dotfiles`, or `replaced` is missing, both commands print
`No preserved copies.` and exit `0`. When one of them is not a real directory
owned by the user, or `dotfiles` or `replaced` does not have mode `0700`, both
commands print an error and exit `3`.

A **valid run** is a direct child of `replaced` that meets every rule:

- its name matches `YYYYMMDDTHHMMSSZ.<suffix>`, with a six-character ASCII
  alphanumeric suffix;
- it is a real directory, not a symbolic link, owned by the user, with mode
  `0700`;
- every entry below it is owned by the user and is either a directory with mode
  `0700` or a regular file with mode `0600`;
- the commands can inspect all of it, including the file count and size.

Every other entry is **unexpected**. It is counted and reported, and never
followed, listed by name, or deleted. Names can contain control characters, so
only the count is printed. An empty or incomplete run from a failed apply is a
valid run: it is listed and counts toward `--keep`.

### Order

Runs are ordered by name with `LC_ALL=C`, newest first. The timestamp has
one-second precision, so two runs from the same second are ordered by their
random suffix, not by the order in which they ran.

### List

`backup list` is read-only. It prints each valid run with its UTC time, name,
file count, and total size in bytes, then the number of unexpected entries when
there are any. It prints no file content and no absolute path: the root appears
as `$XDG_CONFIG_HOME` or `$HOME/.config`.

### Prune

`backup prune --keep <n>` keeps the newest `<n>` valid runs and deletes the
older ones. `<n>` is required and given once. It is `0` or a decimal number of
at most nine digits, with no sign and no leading zero. `--keep 0` deletes every
valid run. A missing, repeated, or invalid value, or an unknown option, exits
`2` before any state is read.

Prune prints the runs that it will delete and the number of unexpected entries.
When nothing is to be deleted, it exits `0` without asking. Otherwise it asks
for exactly `yes`, as apply does. Any other answer, or end of input, deletes
nothing and exits `0`. Without a terminal, prune requires `--yes` and otherwise
exits `2`. `--yes` skips the question.

Prune deletes runs oldest first. Immediately before each run, it checks the
storage directories and the run again. It prints `Deleted: <name>` after each
run is removed. If a check fails, it deletes nothing more and exits `3`. If a
removal fails, it reports `Partly deleted: <name>` and exits `4`. In both cases
it lists every later run as `Not deleted: <name>`. A handled HUP, INT, or TERM
prints the same record and exits `129`, `130`, or `143`.

### Deletion boundary

Copies made by the CLI are its own local state under ADRs 0011 and 0022, not
managed configuration. They are the only thing `backup prune` may delete, and
only valid runs that are direct children of `replaced`. The `replaced`
directory itself, unexpected entries, managed targets, the active selection,
saved profiles, the lock files, modules, and software are never deleted. No
other command deletes copies, and nothing deletes them automatically.

### Relation to other decisions

ADR 0006 and ADR 0007 still apply unchanged to managed targets and software:
apply and every configuration command remove, prune, and clean nothing. This
decision adds a narrow exception for CLI-owned copies only and supersedes
neither. It adds to ADR 0022 and complements its statement that the user
removes old run directories by hand: the user may still do so.

### Limits

- Another process can change a run between the last check and its removal.
  `rm -r` does not follow symbolic links, so at worst it deletes an entry placed
  inside that run.
- A signal or a failure during removal can leave one run partly deleted. The
  output names it.
- There is no restore command and no expiry by age.

## Consequences

- The user can see how many copies exist and remove old ones with one confirmed
  command, without checking paths by hand.
- A wrong name, owner, mode, or file type keeps an entry out of reach of prune,
  so a hand-made or tampered entry needs manual attention.
- Prune is irreversible. It may remove the only copy of an old file, so it always
  shows the runs and asks first unless `--yes` is given.
- Repository automation denies `backup prune`.

## Alternatives considered

- **Prune automatically during apply.** A tool should not decide when the user
  no longer needs an old file.
- **Document manual deletion only.** This is what ADR 0022 delivers. It works,
  but the user must check paths by hand.
- **Expire copies by age.** Possible later. A count is simpler and never removes
  the only copy because time has passed.
- **Report unexpected entries by name.** Names can contain control characters;
  the user can inspect the directory with `ls -la`.

# ADR 0021: Name branches and commits by change type

- Status: Accepted
- Date: 2026-12-17
- Supersedes: ADR 0012 (the task branch form only)
- Superseded by: None

## Context

ADR 0012 named task branches `agent/<description>`. The prefix records who
opened a branch, not what the change does, and it differs from the owner's other
repositories. Commit subjects already used conventional prefixes, but only
"where practical", so history mixed typed and untyped subjects. Some commits also
carried trailers that named the AI tools used to write them.

## Decision

Commit subjects follow Conventional Commits 1.0.0:
`<type>[(<scope>)][!]: <description>`, where the type is one of `feat`, `fix`,
`docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `style` or `revert`.

Task branches use the `<type>/<description>` form with the same types. They
still start from the latest `master`, target `master`, and are deleted after
merge.

A pull request title follows the commit subject form. Commits, branches and pull
requests carry no trace of the AI tools used: no co-author trailer, author or
generated-by line that names a model or an assistant.

The rest of ADR 0012 stands. Existing history on `master` is not rewritten.

## Consequences

A branch name and a commit subject state the kind of change, and a reviewer can
read the type of each change from history without opening it. The same rules
hold in every repository of the owner.

Contributors and agents must choose a type before naming a branch. A change that
spans several types takes the type of its main outcome, or is split.

## Alternatives considered

- **Keep `agent/<description>`.** It names the author's tool rather than the
  change, and it would keep this repository inconsistent with the others.
- **Enforce the forms with a check.** Not selected yet: the owner reviews every
  pull request, and the rule is new. A check can follow if drift appears.

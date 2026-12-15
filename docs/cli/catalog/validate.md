# Validate the catalog

[Command guide](../README.md) / Catalog validation

Check every module and profile definition before discovery or resolution.

Available · Read-only · Chezmoi required.

## Usage

~~~text
dotfiles catalog validate
~~~

## Example

~~~console
$ ./bin/dotfiles catalog validate
catalog valid: 12 modules, 3 profiles
~~~

The counts cover every released module and curated profile.

Validation checks manifest paths, TOML structure, schema fields, identifiers,
documentation paths, platforms, static prerequisite identifiers, compatibility
rules, forbidden provider fields, chezmoi sources, dependencies, conflicts,
ownership, profile
references, and dependency cycles. It never locates or invokes a prerequisite,
applies chezmoi state, or calls a provider.

## Exit codes

- `0` — the catalog is valid.
- `3` — parsing or validation failed.
- `4` — chezmoi or an internal CLI file is unavailable.

If validation fails, fix the first reported error and run the command again.
Catalog maintainers can read the [catalog contract](../../catalog.md).

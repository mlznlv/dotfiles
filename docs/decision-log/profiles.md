# Profile decisions

## 53-1 (2026-12-25): Treat every other Debian-family profile as remote

**Gap:** How does the headless test know which profiles are remote?
[ADR 0016](../adr/0016-define-remote-development-host-contract.md) applies the rule
to `development.remote` and any later remote or server profile, but the catalog
has no field that marks one. Neither the ADR nor issue #53 names a criterion.

**Options:**

| Option | For | Against |
| --- | --- | --- |
| Every profile that supports `debian`, except `shell.minimal` **(chosen)** | Covers a later profile without a change to the test | A later Debian-family desktop profile would need an explicit exception |
| Profiles with a known identifier or name pattern | Never affects a profile that is not remote | Silently misses a profile with an unexpected name |

**Why:** A missed remote profile can break sessions on a host without a console,
while a false failure is visible and starts a review. ADR 0016 exempts only
`shell.minimal` by name. A Debian-family desktop profile, or a catalog field that
marks remote profiles, would change the decision.

**Decided by:** contributor

**Requirement:** `check_headless` in `tests/remote-host-contract.sh`.

**Status:** accepted

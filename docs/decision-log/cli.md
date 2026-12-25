# CLI decisions

## 52-1 (2026-12-25): Pass a fixture os-release file as a function argument

**Gap:** How does a test give platform detection an `os-release` fixture?
[ADR 0016](../adr/0016-define-remote-development-host-contract.md) requires the
test, but `detect_platform` read only `/etc/os-release`. Neither the ADR nor
issue #52 names a way to replace that file.

**Options:**

| Option | For | Against |
| --- | --- | --- |
| Optional argument of `detect_platform` **(chosen)** | A user cannot reach it, and existing callers do not change | A test must source the library instead of running the command |
| Environment variable, like `DOTFILES_SOURCE_DIR` | A test can run the whole command | Adds an override that can silently change the platform of a real run |

**Why:** `--platform` is already the explicit override. A second, hidden one could
make `apply` use the wrong platform. A need to test detection through a whole
command would change the decision.

**Decided by:** contributor

**Requirement:** `detect_platform` in `lib/cli/common.sh` and the detection cases
in `tests/remote-host-contract.sh`.

**Status:** accepted

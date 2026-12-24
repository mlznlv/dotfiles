# Architecture decision records

Architecture decision records explain choices that constrain future work. They
are immutable after acceptance except for factual corrections. A later decision
supersedes an earlier one instead of rewriting history.

## Status values

- **Proposed:** under review and not binding.
- **Accepted:** binding for new work.
- **Superseded:** replaced by a newer ADR.
- **Rejected:** considered and not selected.

## Index

| ADR | Status | Decision |
| --- | --- | --- |
| [0001](0001-use-chezmoi-as-the-foundation.md) | Accepted | Use chezmoi as the foundation |
| [0002](0002-use-modules-and-profiles-for-composition.md) | Accepted | Use modules and profiles for composition |
| [0003](0003-use-toml-for-declarative-catalogs.md) | Accepted | Use TOML for declarative catalogs |
| [0004](0004-enforce-single-provider-ownership.md) | Accepted | Enforce single-provider ownership |
| [0005](0005-provide-a-thin-dotfiles-cli.md) | Accepted | Provide a thin dotfiles CLI |
| [0006](0006-define-phase-3-execution-contract.md) | Accepted | Define the Phase 3 execution contract |
| [0007](0007-define-configuration-only-modules.md) | Accepted | Define configuration-only modules |
| [0008](0008-define-portable-share-artifact-discovery.md) | Accepted | Define portable share artifact discovery |
| [0009](0009-define-pre-release-schema-versioning.md) | Accepted | Define pre-release schema versioning |
| [0010](0010-define-selection-aware-shell-rendering.md) | Accepted | Define selection-aware shell rendering |
| [0011](0011-define-local-configuration-workflow.md) | Accepted | Define the local configuration workflow |
| [0012](0012-consolidate-development-on-master.md) | Accepted | Consolidate development on master |
| [0013](0013-define-saved-and-portable-profiles.md) | Accepted | Define saved and portable profiles |
| [0014](0014-allow-standalone-optional-tool-modules.md) | Accepted | Allow standalone optional tool modules |
| [0015](0015-define-macos-workstation-profiles.md) | Accepted | Define macOS workstation profiles |
| [0016](0016-define-remote-development-host-contract.md) | Proposed | Define the remote development host contract |
| [0017](0017-allow-one-user-owned-zsh-include.md) | Accepted | Allow one user-owned Zsh include |
| [0018](0018-extend-the-zsh-activation-order.md) | Accepted | Extend the Zsh activation order |
| [0019](0019-define-macos-application-presence.md) | Accepted | Define macOS application presence |
| [0020](0020-extend-the-development-workstation-profile.md) | Accepted | Extend the development workstation profile |
| [0021](0021-name-branches-and-commits-by-change-type.md) | Accepted | Name branches and commits by change type |
| [0022](0022-preserve-replaced-files-on-apply.md) | Accepted | Preserve replaced files on apply |
| [0023](0023-list-and-prune-preserved-copies.md) | Accepted | List and prune preserved copies |

ADR 0007 partially supersedes ADRs 0004 and 0006. Their unaffected safety
decisions and immutable historical text remain accepted.

ADR 0008 replaces ADR 0007's fixed artifact roots with explicit, XDG,
HOME-derived, and generic system data roots. Command and artifact presence
checking is implemented.

ADR 0009 supersedes only ADR 0007's schema-numbering and compatibility clauses.
Its substantive configuration-only decisions remain accepted.

ADR 0010 defines an ephemeral render context, exact shell-target ownership,
and selection-aware activation for the later managed-shell implementation.

ADRs 0017 and 0018 supersede only ADR 0010's activation order, shell source
mappings, and artifact path rule. They add a user-owned include and fixed
positions for later Zsh integrations. ADR 0014 defines standalone tool modules.

ADR 0020 supersedes only the module list of `development.workstation` in ADR 0015.

ADR 0021 supersedes only the task branch form of ADR 0012.

ADR 0022 defines copies of replaced files. It adds to ADRs 0006 and 0011 and
supersedes neither.

ADR 0023 defines `backup list` and `backup prune` for those copies. It adds to
ADR 0022, and limits deletion to the CLI's own copies. ADRs 0006 and 0007 still
exclude removal of managed configuration and software.

ADR 0011 defines a CLI-owned active-selection file and the Phase 4 command,
precedence, safety, inspection, and cache boundaries. Its acceptance introduces
no released behavior; focused implementation increments must still ship.

ADR 0013 defines saved and portable profile data and commands.
Issues #47 and #48 delivered the local profile library and portable transfer.

Copy [the template](0000-template.md) when proposing a new decision. Use the next
four-digit sequence number and a lowercase kebab-case filename.

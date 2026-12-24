#!/usr/bin/env bash

# Stands in for rm during backup prune. Only for the run named in
# DOTFILES_RM_PROBE_NAME, it deletes one file and fails, makes the run at
# DOTFILES_RM_PROBE_PATH unsafe, or sends TERM to the CLI before deleting.
set -u

target=${!#}
case "$target" in
    */dotfiles/replaced/"${DOTFILES_RM_PROBE_NAME:-}")
        case "${DOTFILES_RM_PROBE_MODE:-}" in
            partial)
                /bin/rm -f -- "${target}/.zshrc"
                exit 1
                ;;
            unsafe-next) /bin/chmod 755 "$DOTFILES_RM_PROBE_PATH" ;;
            term) kill -TERM "$PPID" ;;
        esac
        ;;
esac
exec /bin/rm "$@"

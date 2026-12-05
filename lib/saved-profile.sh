# Fixed source-only saved-profile facade (ADR 0013). Dependency order is format,
# store, then publish. The config-state facade must already be loaded: these
# leaves reuse its identifier, storage, descriptor, lock, and flush helpers.

DOTFILES_SAVED_PROFILE_LOADER_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || {
    printf 'error: saved profile component root is unavailable\n' >&2
    return 4
}

if [ ! -r "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/format.sh" ]; then
    printf 'error: required saved profile component format is unavailable\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
fi
# shellcheck source=saved-profile/format.sh
source "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/format.sh" || {
    printf 'error: required saved profile component format failed to load\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
}

if [ ! -r "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/store.sh" ]; then
    printf 'error: required saved profile component store is unavailable\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
fi
# shellcheck source=saved-profile/store.sh
source "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/store.sh" || {
    printf 'error: required saved profile component store failed to load\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
}

if [ ! -r "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/publish.sh" ]; then
    printf 'error: required saved profile component publish is unavailable\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
fi
# shellcheck source=saved-profile/publish.sh
source "$DOTFILES_SAVED_PROFILE_LOADER_DIR/saved-profile/publish.sh" || {
    printf 'error: required saved profile component publish failed to load\n' >&2
    unset DOTFILES_SAVED_PROFILE_LOADER_DIR
    return 4
}

unset DOTFILES_SAVED_PROFILE_LOADER_DIR

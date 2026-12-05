# Source-only create-only publication. An exact-path link is the commit point.

dotfiles_saved_profile_uncertain_error() {
    printf 'error: saved profile publication could not be confirmed\n' >&2
    printf 'Run dotfiles profile inspect %s before relying on it.\n' "$DOTFILES_SAVED_PROFILE_NAME" >&2
}

dotfiles_saved_profile_io_error() {
    printf 'error: saved profile was not published because a filesystem operation failed\n' >&2
}

dotfiles_saved_profile_matches_body() {
    local file=$1

    dotfiles_saved_profile_file_is_safe "$file" || return 1
    printf '%s\n' "$DOTFILES_SAVED_PROFILE_PROPOSED" | cmp -s - "$file"
}

dotfiles_saved_profile_writable_tree_is_safe() {
    dotfiles_config_revalidate_directories || return 1
    dotfiles_saved_profile_directory_is_safe || return 1
    [ -w "$DOTFILES_SAVED_PROFILE_DIRECTORY" ]
}

dotfiles_saved_profile_prepare_directory() {
    if [ ! -e "$DOTFILES_SAVED_PROFILE_DIRECTORY" ] && [ ! -L "$DOTFILES_SAVED_PROFILE_DIRECTORY" ]; then
        umask 077
        # A cooperating writer may create it first; the safety check decides.
        if mkdir "$DOTFILES_SAVED_PROFILE_DIRECTORY" 2>/dev/null; then
            chmod 700 "$DOTFILES_SAVED_PROFILE_DIRECTORY" 2>/dev/null || {
                dotfiles_saved_profile_io_error
                return 4
            }
        fi
    fi
    if [ ! -e "$DOTFILES_SAVED_PROFILE_DIRECTORY" ] && [ ! -L "$DOTFILES_SAVED_PROFILE_DIRECTORY" ]; then
        dotfiles_saved_profile_io_error
        return 4
    fi
    dotfiles_saved_profile_writable_tree_is_safe || {
        dotfiles_config_storage_error
        return 3
    }
}

# An existing destination is never replaced. Identical safe bytes succeed.
dotfiles_saved_profile_settle_existing() {
    local modules=$1

    dotfiles_saved_profile_read_file || return $?
    if [ "$DOTFILES_SAVED_PROFILE_MODULES" != "$modules" ]; then
        dotfiles_saved_profile_error 'already exists with different contents'
        return 3
    fi
    dotfiles_config_release_lock || {
        dotfiles_saved_profile_uncertain_error
        return 4
    }
    DOTFILES_SAVED_PROFILE_RESULT=unchanged
}

# Sets DOTFILES_SAVED_PROFILE_RESULT to "created" or "unchanged". The caller has
# validated the composition. Runs in the caller's shell so signal traps apply.
dotfiles_saved_profile_publish_core() {
    local private_root=$1
    local name=$2
    local modules=$3
    local link_status=0
    local failed=0

    DOTFILES_SAVED_PROFILE_RESULT=
    dotfiles_config_initialize_operation "$private_root"
    DOTFILES_CONFIG_LOCK_KIND=profile
    DOTFILES_SAVED_PROFILE_NAME=$name
    dotfiles_saved_profile_build_body "$modules" || {
        printf 'error: composition exceeds the saved profile format limits\n' >&2
        return 3
    }
    DOTFILES_SAVED_PROFILE_PROPOSED=$DOTFILES_SAVED_PROFILE_BODY
    dotfiles_config_require_tools || return $?
    command -v head >/dev/null 2>&1 && command -v link >/dev/null 2>&1 || {
        printf 'error: saved profile publication requirements are unavailable\n' >&2
        return 4
    }

    dotfiles_config_derive_root "$private_root" || return $?
    dotfiles_config_prepare_root || return $?
    dotfiles_config_prepare_directory || return $?
    dotfiles_saved_profile_set_paths "$name"
    DOTFILES_CONFIG_LOCK_PATH="${DOTFILES_CONFIG_DIRECTORY}/profiles.lock"
    dotfiles_saved_profile_prepare_directory || return $?

    dotfiles_config_acquire_lock || return $?
    dotfiles_saved_profile_writable_tree_is_safe || {
        dotfiles_config_storage_error
        return 3
    }
    if [ -e "$DOTFILES_SAVED_PROFILE_PATH" ] || [ -L "$DOTFILES_SAVED_PROFILE_PATH" ]; then
        dotfiles_saved_profile_settle_existing "$modules"
        return $?
    fi

    dotfiles_config_make_private_file temp "${DOTFILES_SAVED_PROFILE_DIRECTORY}/.profile.tmp.XXXXXX" || {
        dotfiles_saved_profile_io_error
        return 4
    }
    printf '%s\n' "$DOTFILES_SAVED_PROFILE_PROPOSED" > "$DOTFILES_CONFIG_TEMP_PATH" &&
        dotfiles_config_hook AFTER_TEMP_WRITE &&
        dotfiles_saved_profile_matches_body "$DOTFILES_CONFIG_TEMP_PATH" &&
        dotfiles_config_flush FILE "$DOTFILES_CONFIG_TEMP_PATH" || {
        dotfiles_saved_profile_io_error
        return 4
    }

    if ! dotfiles_saved_profile_writable_tree_is_safe ||
        ! dotfiles_config_owned_path_matches "$DOTFILES_CONFIG_TEMP_PATH" "$DOTFILES_CONFIG_TEMP_IDENTITY" ||
        ! dotfiles_saved_profile_matches_body "$DOTFILES_CONFIG_TEMP_PATH" ||
        [ -e "$DOTFILES_SAVED_PROFILE_PATH" ] || [ -L "$DOTFILES_SAVED_PROFILE_PATH" ]; then
        dotfiles_saved_profile_error 'changed during publication'
        return 3
    fi

    DOTFILES_CONFIG_COMMIT_CRITICAL=1
    dotfiles_config_hook BEFORE_LINK || failed=1
    # A signal or failure observed before the link publishes nothing.
    if [ "$DOTFILES_CONFIG_PENDING_SIGNAL" -ne 0 ]; then
        return "$DOTFILES_CONFIG_PENDING_SIGNAL"
    fi
    if [ "$failed" -ne 0 ]; then
        DOTFILES_CONFIG_COMMIT_CRITICAL=0
        dotfiles_saved_profile_io_error
        return 4
    fi

    # link(1) names the exact destination and never descends into a directory.
    command link "$DOTFILES_CONFIG_TEMP_PATH" "$DOTFILES_SAVED_PROFILE_PATH" 2>/dev/null || link_status=$?
    if [ "$link_status" -ne 0 ]; then
        if dotfiles_config_owned_path_matches "$DOTFILES_SAVED_PROFILE_PATH" "$DOTFILES_CONFIG_TEMP_IDENTITY"; then
            failed=1
        else
            DOTFILES_CONFIG_COMMIT_CRITICAL=0
            if [ "$DOTFILES_CONFIG_PENDING_SIGNAL" -ne 0 ]; then
                return "$DOTFILES_CONFIG_PENDING_SIGNAL"
            fi
            if [ -e "$DOTFILES_SAVED_PROFILE_PATH" ] || [ -L "$DOTFILES_SAVED_PROFILE_PATH" ]; then
                dotfiles_saved_profile_error 'already exists and was preserved'
                return 3
            fi
            dotfiles_saved_profile_io_error
            return 4
        fi
    fi

    # Committed: never roll back. Report anything unconfirmed as uncertain.
    dotfiles_config_hook AFTER_LINK || failed=1
    if dotfiles_config_owned_path_matches "$DOTFILES_CONFIG_TEMP_PATH" "$DOTFILES_CONFIG_TEMP_IDENTITY" &&
        rm -f "$DOTFILES_CONFIG_TEMP_PATH" 2>/dev/null; then
        DOTFILES_CONFIG_TEMP_OWNED=0
    else
        failed=1
    fi
    dotfiles_saved_profile_writable_tree_is_safe &&
        dotfiles_saved_profile_matches_body "$DOTFILES_SAVED_PROFILE_PATH" || failed=1
    dotfiles_config_flush DIRECTORY "$DOTFILES_SAVED_PROFILE_DIRECTORY" || failed=1
    dotfiles_config_release_lock || failed=1
    DOTFILES_CONFIG_COMMIT_CRITICAL=0

    # Uncertainty outranks a deferred signal so the user is told to inspect.
    if [ "$failed" -ne 0 ]; then
        dotfiles_saved_profile_uncertain_error
        return 4
    fi
    if [ "$DOTFILES_CONFIG_PENDING_SIGNAL" -ne 0 ]; then
        return "$DOTFILES_CONFIG_PENDING_SIGNAL"
    fi
    DOTFILES_SAVED_PROFILE_RESULT=created
}

dotfiles_saved_profile_publish_internal() (
    [ "$#" -eq 3 ] || return 4
    dotfiles_saved_profile_publish_core "$1" "$2" "$3" || return $?
    printf '%s\n' "$DOTFILES_SAVED_PROFILE_RESULT"
)

dotfiles_saved_profile_publish() {
    [ "$#" -eq 2 ] || return 4
    dotfiles_saved_profile_publish_core "" "$1" "$2"
}

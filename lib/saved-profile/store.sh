# Source-only saved-profile paths, path safety, verified reads, and loading.

dotfiles_saved_profile_set_paths() {
    local name=$1

    dotfiles_config_set_paths
    DOTFILES_SAVED_PROFILE_NAME=$name
    DOTFILES_SAVED_PROFILE_DIRECTORY="${DOTFILES_CONFIG_DIRECTORY}/profiles"
    DOTFILES_SAVED_PROFILE_PATH="${DOTFILES_SAVED_PROFILE_DIRECTORY}/${name}.toml"
}

dotfiles_saved_profile_error() {
    printf 'error: saved profile at %s/dotfiles/profiles/%s.toml %s\n' \
        "$DOTFILES_CONFIG_ROOT_LABEL" "$DOTFILES_SAVED_PROFILE_NAME" "$1" >&2
}

dotfiles_saved_profile_directory_is_safe() {
    dotfiles_config_real_directory_is_safe "$DOTFILES_SAVED_PROFILE_DIRECTORY" || return 1
    [ "$(dotfiles_config_stat_mode "$DOTFILES_SAVED_PROFILE_DIRECTORY")" = 700 ] || return 1
    [ -r "$DOTFILES_SAVED_PROFILE_DIRECTORY" ] && [ -x "$DOTFILES_SAVED_PROFILE_DIRECTORY" ]
}

# A published profile may keep a second link if a writer was killed before
# removing its temporary name, so the link count is deliberately not checked.
dotfiles_saved_profile_file_is_safe() {
    local path=$1

    [ ! -L "$path" ] || return 1
    [ -f "$path" ] && [ -r "$path" ] || return 1
    [ "$(dotfiles_config_stat_owner "$path")" = "$(id -u)" ] || return 1
    [ "$(dotfiles_config_stat_mode "$path")" = 600 ]
}

dotfiles_saved_profile_tree_is_safe() {
    dotfiles_config_validate_read_directories || return 1
    dotfiles_saved_profile_directory_is_safe || return 1
    dotfiles_saved_profile_file_is_safe "$DOTFILES_SAVED_PROFILE_PATH"
}

# Reads once through a descriptor verified against the checked file. Sets
# DOTFILES_SAVED_PROFILE_RAW (content plus sentinel) and _SIZE.
dotfiles_saved_profile_read_once() {
    local identity=$1
    local size
    local raw=
    local status=0
    local LC_ALL=C

    # The shared descriptor helpers open DOTFILES_CONFIG_STATE_PATH.
    DOTFILES_CONFIG_STATE_PATH=$DOTFILES_SAVED_PROFILE_PATH
    dotfiles_config_open_read_handle || return 4
    if [ "$(dotfiles_config_read_handle_identity)" != "$identity" ] ||
        ! dotfiles_saved_profile_tree_is_safe; then
        status=3
    fi
    if [ "$status" -eq 0 ]; then
        size=$(dotfiles_config_stat_followed_size "/dev/fd/${DOTFILES_CONFIG_READ_FD}") || status=4
    fi
    if [ "$status" -eq 0 ] && ! [ "$size" -le 16384 ] 2>/dev/null; then
        status=3
    fi
    if [ "$status" -eq 0 ]; then
        # Some Bash releases warn about NUL bytes; the size check rejects them.
        { raw=$(head -c 16385 <&"$DOTFILES_CONFIG_READ_FD" && printf x); } 2>/dev/null || status=4
    fi
    if [ "$status" -eq 0 ] &&
        [ "$(dotfiles_config_stat_followed_size "/dev/fd/${DOTFILES_CONFIG_READ_FD}")" != "$size" ]; then
        status=3
    fi
    dotfiles_config_close_read_handle
    [ "$status" -eq 0 ] || return "$status"
    dotfiles_saved_profile_tree_is_safe || return 3
    [ "$(dotfiles_config_stat_identity "$DOTFILES_SAVED_PROFILE_PATH")" = "$identity" ] || return 3
    DOTFILES_SAVED_PROFILE_RAW=$raw
    DOTFILES_SAVED_PROFILE_SIZE=$size
}

# Verifies safety, reads twice, and parses. Resolution is the caller's job.
dotfiles_saved_profile_read_file() {
    local identity
    local first_raw
    local status

    DOTFILES_SAVED_PROFILE_MODULES=
    dotfiles_saved_profile_tree_is_safe || {
        dotfiles_saved_profile_error 'is unsafe'
        return 3
    }
    identity=$(dotfiles_config_stat_identity "$DOTFILES_SAVED_PROFILE_PATH") || return 4
    DOTFILES_CONFIG_READ_DEVICE=$(dotfiles_config_stat_device "$DOTFILES_SAVED_PROFILE_PATH") || return 4
    DOTFILES_CONFIG_READ_FD=
    DOTFILES_CONFIG_READ_FD_OPEN=0

    dotfiles_saved_profile_read_once "$identity"
    status=$?
    if [ "$status" -eq 0 ]; then
        first_raw=$DOTFILES_SAVED_PROFILE_RAW
        dotfiles_saved_profile_read_once "$identity"
        status=$?
        [ "$status" -ne 0 ] || [ "$first_raw" = "$DOTFILES_SAVED_PROFILE_RAW" ] || status=3
    fi
    if [ "$status" -ne 0 ]; then
        dotfiles_saved_profile_error 'could not be read safely'
        return "$status"
    fi

    dotfiles_saved_profile_parse_raw "$DOTFILES_SAVED_PROFILE_RAW" "$DOTFILES_SAVED_PROFILE_SIZE"
    case $? in
        0) return 0 ;;
        5)
            printf 'error: unsupported saved profile schema\n' >&2
            dotfiles_saved_profile_error 'was not read'
            ;;
        *) dotfiles_saved_profile_error 'is invalid' ;;
    esac
    return 3
}

# Derives the configuration root, its diagnostic label, and the profile paths.
dotfiles_saved_profile_initialize_read() {
    local private_root=$1
    local name=$2

    DOTFILES_CONFIG_OPERATION_MODE=read
    DOTFILES_CONFIG_PRIVATE_ROOT_ACTIVE=$private_root
    dotfiles_config_derive_root "$private_root" || return $?
    dotfiles_saved_profile_set_paths "$name"
}

# Strict non-mutating load: safe storage, canonical bytes, fresh composition.
# Sets DOTFILES_SAVED_PROFILE_MODULES and DOTFILES_SAVED_PROFILE_RESOLVED.
dotfiles_saved_profile_load_core() {
    local private_root=$1
    local name=$2
    local platform=$3
    local status
    local tool

    DOTFILES_SAVED_PROFILE_RESOLVED=
    dotfiles_config_require_read_tools || return $?
    for tool in head uname; do
        command -v "$tool" >/dev/null 2>&1 || {
            printf 'error: saved profile read requirements are unavailable\n' >&2
            return 4
        }
    done
    dotfiles_saved_profile_initialize_read "$private_root" "$name" || return $?

    if [ ! -e "$DOTFILES_SAVED_PROFILE_PATH" ] && [ ! -L "$DOTFILES_SAVED_PROFILE_PATH" ]; then
        dotfiles_saved_profile_error 'does not exist or is not reachable'
        return 3
    fi
    dotfiles_saved_profile_read_file || return $?

    DOTFILES_SAVED_PROFILE_RESOLVED=$(run_catalog resolve "$platform" 0 "" "" \
        "$DOTFILES_SAVED_PROFILE_MODULES" "" 2>/dev/null)
    status=$?
    if [ "$status" -ne 0 ] || [ -z "$DOTFILES_SAVED_PROFILE_RESOLVED" ]; then
        dotfiles_saved_profile_error "is not a valid composition for ${platform}"
        [ "$status" -eq 4 ] && return 4
        return 3
    fi
}

dotfiles_saved_profile_load() {
    [ "$#" -eq 2 ] || return 4
    dotfiles_saved_profile_load_core "" "$1" "$2"
}

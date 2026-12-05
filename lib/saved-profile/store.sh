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

# Freshly resolves requested modules into DOTFILES_SAVED_PROFILE_RESOLVED. Raw
# catalog output is never relayed. Returns 4, already reported, when resolution
# is unavailable, and 3, for the caller to report, when composition is invalid.
dotfiles_saved_profile_resolve() {
    local platform=$1
    local modules=$2
    local status

    DOTFILES_SAVED_PROFILE_RESOLVED=$(run_catalog resolve "$platform" 0 "" "" "$modules" "" 2>/dev/null)
    status=$?
    if [ "$status" -eq 4 ]; then
        printf 'error: saved profile composition could not be checked because Chezmoi or the catalog is unavailable\n' >&2
        return 4
    fi
    [ "$status" -eq 0 ] && [ -n "$DOTFILES_SAVED_PROFILE_RESOLVED" ] || return 3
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

    dotfiles_saved_profile_resolve "$platform" "$DOTFILES_SAVED_PROFILE_MODULES"
    status=$?
    [ "$status" -ne 3 ] || dotfiles_saved_profile_error "is not a valid composition for ${platform}"
    return "$status"
}

dotfiles_saved_profile_load() {
    [ "$#" -eq 2 ] || return 4
    dotfiles_saved_profile_load_core "" "$1" "$2"
}

# Import diagnostics never name the snapshot or repeat any input.
dotfiles_saved_profile_input_error() {
    printf 'error: saved profile input %s\n' "$1" >&2
}

dotfiles_saved_profile_discard_input() {
    [ "${DOTFILES_CONFIG_SNAPSHOT_OWNED:-0}" -eq 1 ] || return 0
    if dotfiles_config_owned_path_matches "$DOTFILES_CONFIG_SNAPSHOT_PATH" "$DOTFILES_CONFIG_SNAPSHOT_IDENTITY"; then
        rm -f "$DOTFILES_CONFIG_SNAPSHOT_PATH" 2>/dev/null || return 1
    fi
    DOTFILES_CONFIG_SNAPSHOT_OWNED=0
}

# Stops and reaps the input reader only while it is still a running job of this
# shell, so a finished reader's reused PID is never signaled.
dotfiles_saved_profile_stop_reader() {
    local running

    [ -n "${DOTFILES_SAVED_PROFILE_READER_PID:-}" ] || return 0
    for running in $(jobs -pr); do
        [ "$running" = "$DOTFILES_SAVED_PROFILE_READER_PID" ] || continue
        # KILL, because an inherited ignored TERM would leave the reader blocked.
        # It writes only disposable snapshot bytes, so nothing needs flushing.
        kill -KILL "$running" 2>/dev/null
        wait "$running" 2>/dev/null
    done
    DOTFILES_SAVED_PROFILE_READER_PID=
}

# EXIT cleanup. A repeated signal must not interrupt it.
dotfiles_saved_profile_exit_input() {
    trap '' HUP INT TERM
    dotfiles_saved_profile_stop_reader
    dotfiles_saved_profile_discard_input
}

# Copies at most 16385 bytes of standard input into the snapshot. A background
# reader keeps the shell in an interruptible wait, so a signal sent only to the
# CLI stops a blocked read. Descriptor 3 carries the original standard input,
# which a background job would otherwise lose. Signals are deferred until the
# reader's PID is registered for cleanup.
dotfiles_saved_profile_read_input_bytes() {
    local status=0

    DOTFILES_CONFIG_COMMIT_CRITICAL=1
    # Single-byte blocks make the count a byte bound even across short reads.
    {
        {
            dd bs=1 count=16385 2>/dev/null <&3 > "$DOTFILES_CONFIG_SNAPSHOT_PATH" 3<&- &
            DOTFILES_SAVED_PROFILE_READER_PID=$!
        } 3<&0
    } 2>/dev/null
    DOTFILES_CONFIG_COMMIT_CRITICAL=0
    [ "$DOTFILES_CONFIG_PENDING_SIGNAL" -eq 0 ] || exit "$DOTFILES_CONFIG_PENDING_SIGNAL"
    # A failed redirection leaves no reader to wait for.
    [ -n "$DOTFILES_SAVED_PROFILE_READER_PID" ] || return 4
    wait "$DOTFILES_SAVED_PROFILE_READER_PID" || status=4
    DOTFILES_SAVED_PROFILE_READER_PID=
    return "$status"
}

# Creates the private snapshot outside the profile store. Signals are deferred
# until its ownership is recorded, so a handled exit can always remove it.
dotfiles_saved_profile_create_input_snapshot() {
    local parent
    local status=0

    parent=$(CDPATH= cd -- "${TMPDIR:-/tmp}" 2>/dev/null && pwd -P) || return 4
    case "${parent%/}/" in
        "${DOTFILES_SAVED_PROFILE_DIRECTORY}/"*) return 4 ;;
    esac

    DOTFILES_CONFIG_SNAPSHOT_OWNED=0
    DOTFILES_SAVED_PROFILE_READER_PID=
    DOTFILES_CONFIG_PENDING_SIGNAL=0
    DOTFILES_CONFIG_COMMIT_CRITICAL=1
    trap dotfiles_saved_profile_exit_input EXIT
    trap 'dotfiles_config_handle_signal 129' HUP
    trap 'dotfiles_config_handle_signal 130' INT
    trap 'dotfiles_config_handle_signal 143' TERM
    dotfiles_config_make_private_file snapshot "${parent%/}/dotfiles-import.XXXXXX" || status=4
    DOTFILES_CONFIG_COMMIT_CRITICAL=0
    [ "$DOTFILES_CONFIG_PENDING_SIGNAL" -eq 0 ] || exit "$DOTFILES_CONFIG_PENDING_SIGNAL"
    return "$status"
}

# Reads standard input into the snapshot, then validates only those fixed bytes.
dotfiles_saved_profile_check_input() {
    local platform=$1
    local size
    local raw=
    local status
    local LC_ALL=C

    dotfiles_saved_profile_read_input_bytes || {
        dotfiles_saved_profile_input_error 'could not be read'
        return 4
    }
    size=$({ wc -c < "$DOTFILES_CONFIG_SNAPSHOT_PATH"; } 2>/dev/null) || size=
    size=${size//[[:space:]]/}
    [[ $size =~ ^[0-9]+$ ]] || {
        dotfiles_saved_profile_input_error 'could not be read'
        return 4
    }
    if [ "$size" -gt 16384 ]; then
        dotfiles_saved_profile_input_error 'exceeds 16384 bytes'
        return 3
    fi
    # Some Bash releases warn about NUL bytes; the size check rejects them.
    { raw=$(cat "$DOTFILES_CONFIG_SNAPSHOT_PATH" && printf x); } 2>/dev/null || {
        dotfiles_saved_profile_input_error 'could not be read'
        return 4
    }

    dotfiles_saved_profile_parse_raw "$raw" "$size" 2>/dev/null
    case $? in
        0) ;;
        5)
            printf 'error: unsupported saved profile schema\n' >&2
            return 3
            ;;
        *)
            dotfiles_saved_profile_input_error 'is invalid'
            return 3
            ;;
    esac

    dotfiles_saved_profile_resolve "$platform" "$DOTFILES_SAVED_PROFILE_MODULES"
    status=$?
    [ "$status" -ne 3 ] || dotfiles_saved_profile_input_error "is not a valid composition for ${platform}"
    return "$status"
}

# Accepts standard input for the named profile without touching profile state.
# Sets DOTFILES_SAVED_PROFILE_MODULES and removes the snapshot before returning.
# Runs in the caller's shell so signal traps apply; publish installs its own.
dotfiles_saved_profile_accept_input() {
    local name=$1
    local platform=$2
    local status=0
    local tool

    for tool in cat chmod dd id mktemp rm stat uname wc; do
        command -v "$tool" >/dev/null 2>&1 || {
            printf 'error: saved profile import requirements are unavailable\n' >&2
            return 4
        }
    done
    DOTFILES_CONFIG_OPERATION_MODE=write
    DOTFILES_CONFIG_PRIVATE_ROOT_ACTIVE=
    dotfiles_config_derive_root "" || return $?
    dotfiles_saved_profile_set_paths "$name"

    DOTFILES_SAVED_PROFILE_MODULES=
    if dotfiles_saved_profile_create_input_snapshot; then
        dotfiles_saved_profile_check_input "$platform" || status=$?
    else
        dotfiles_saved_profile_input_error 'could not be held privately'
        status=4
    fi
    if ! dotfiles_saved_profile_discard_input; then
        dotfiles_saved_profile_input_error 'snapshot could not be removed'
        status=4
    fi
    trap - EXIT HUP INT TERM
    return "$status"
}

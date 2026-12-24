# Source-only listing and pruning of the copies that apply keeps of replaced
# files (ADR 0023). Only valid run directories directly below
# <root>/dotfiles/replaced are listed or deleted; every other entry is counted,
# reported, and never followed or deleted.

dotfiles_backup_require_tools() {
    local local_tool

    for local_tool in awk find id sort stat "$@"; do
        command -v "$local_tool" >/dev/null 2>&1 || {
            printf 'error: replaced-file copy requirements are unavailable\n' >&2
            return 4
        }
    done
}

dotfiles_backup_storage_error() {
    printf 'error: unsafe storage for replaced-file copies under %s/dotfiles\n' "$DOTFILES_CONFIG_ROOT_LABEL" >&2
    printf 'Use real directories that you own, with dotfiles and replaced at mode 0700. Nothing was deleted.\n' >&2
}

# A run name is exactly the one that apply creates: a UTC timestamp, a dot, and
# a six-character alphanumeric suffix. Explicit lists keep the match locale-free.
dotfiles_backup_name_is_valid() {
    local local_digit='[0123456789]'
    local local_alnum='[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789]'
    local local_pattern="^${local_digit}{8}T${local_digit}{6}Z[.]${local_alnum}{6}\$"

    [[ $1 =~ $local_pattern ]]
}

dotfiles_backup_directory_is_safe() {
    dotfiles_config_real_directory_is_safe "$1" || return 1
    [ -r "$1" ] && [ -x "$1" ] || return 1
    [ "$1" = "$DOTFILES_CONFIG_ROOT" ] || [ "$(dotfiles_config_stat_mode "$1")" = 700 ]
}

# Sets DOTFILES_BACKUP_DIRECTORY without creating anything. Returns 0 when the
# directory exists and is safe, 1 when it or a parent is absent, 3 when unsafe.
dotfiles_backup_storage_status() {
    local local_path

    DOTFILES_BACKUP_DIRECTORY=
    dotfiles_config_derive_root "" 2>/dev/null || return 3
    DOTFILES_BACKUP_DIRECTORY="${DOTFILES_CONFIG_ROOT}/dotfiles/replaced"
    for local_path in "$DOTFILES_CONFIG_ROOT" "${DOTFILES_CONFIG_ROOT}/dotfiles" "$DOTFILES_BACKUP_DIRECTORY"; do
        if [ ! -e "$local_path" ] && [ ! -L "$local_path" ]; then
            return 1
        fi
        dotfiles_backup_directory_is_safe "$local_path" || return 3
    done
}

# A valid run is a real, user-owned 0700 directory whose every entry is owned by
# the user and is a 0700 directory or a 0600 regular file. A failed walk is invalid.
dotfiles_backup_run_is_valid() {
    local local_run=$1
    local local_offending

    dotfiles_backup_name_is_valid "${local_run##*/}" || return 1
    dotfiles_config_real_directory_is_safe "$local_run" || return 1
    [ "$(dotfiles_config_stat_mode "$local_run")" = 700 ] || return 1
    [ -r "$local_run" ] && [ -x "$local_run" ] || return 1
    local_offending=$(find -P "$local_run" -mindepth 1 ! \( -user "$(id -u)" \
        \( \( -type d -perm 700 \) -o \( -type f -perm 600 \) \) \) -print 2>/dev/null) || return 1
    [ -z "$local_offending" ]
}

# Prints "<file count> <total bytes>" for a valid run, or fails.
dotfiles_backup_run_stats() {
    local local_run=$1
    local local_sizes

    if stat -f '%z' "$local_run" >/dev/null 2>&1; then
        local_sizes=$(find -P "$local_run" -type f -exec stat -f '%z' {} + 2>/dev/null) || return 1
    else
        local_sizes=$(find -P "$local_run" -type f -exec stat -c '%s' {} + 2>/dev/null) || return 1
    fi
    printf '%s\n' "$local_sizes" | LC_ALL=C awk '
        NF == 0 { next }
        $0 !~ /^[0-9]+$/ { invalid = 1; exit }
        { count++; total += $0 }
        END {
            if (invalid) exit 1
            printf "%d %.0f\n", count, total
        }
    '
}

# Sets DOTFILES_BACKUP_RUNS to "<name> <count> <bytes>" lines, newest first, and
# DOTFILES_BACKUP_UNEXPECTED to the number of other entries. Names are never
# printed for unexpected entries because they can hold control characters.
dotfiles_backup_scan() {
    local local_records

    DOTFILES_BACKUP_RUNS=
    DOTFILES_BACKUP_UNEXPECTED=0
    local_records=$(
        shopt -s nullglob dotglob
        for local_entry in "${DOTFILES_BACKUP_DIRECTORY}"/*; do
            case "${local_entry##*/}" in (.|..) continue ;; esac
            if dotfiles_backup_run_is_valid "$local_entry" &&
                local_stats=$(dotfiles_backup_run_stats "$local_entry"); then
                printf 'V %s %s\n' "${local_entry##*/}" "$local_stats"
            else
                printf 'U\n'
            fi
        done
    ) || return 4
    DOTFILES_BACKUP_UNEXPECTED=$(printf '%s\n' "$local_records" | LC_ALL=C awk '$0 == "U" { count++ } END { print count + 0 }')
    DOTFILES_BACKUP_RUNS=$(printf '%s\n' "$local_records" | LC_ALL=C awk '$1 == "V" { print $2, $3, $4 }' |
        LC_ALL=C sort -r)
}

dotfiles_backup_run_count() {
    printf '%s' "$DOTFILES_BACKUP_RUNS" | LC_ALL=C awk 'NF { count++ } END { print count + 0 }'
}

dotfiles_backup_plural() {
    if [ "$1" -eq 1 ]; then
        printf '%s %s' "$1" "$2"
    else
        printf '%s %ss' "$1" "$2"
    fi
}

dotfiles_backup_format_run() {
    local local_name=$1
    local local_count=$2
    local local_bytes=$3

    printf '  %s  %s-%s-%s %s:%s:%s UTC  %s, %s\n' "$local_name" \
        "${local_name:0:4}" "${local_name:4:2}" "${local_name:6:2}" \
        "${local_name:9:2}" "${local_name:11:2}" "${local_name:13:2}" \
        "$(dotfiles_backup_plural "$local_count" file)" "$(dotfiles_backup_plural "$local_bytes" byte)"
}

dotfiles_backup_report_unexpected() {
    [ "$DOTFILES_BACKUP_UNEXPECTED" -eq 0 ] ||
        printf 'Unexpected entries not touched: %s\n' "$DOTFILES_BACKUP_UNEXPECTED"
}

# Loads the storage state and the runs. Returns 0 with runs or an empty result
# loaded, 3 for unsafe storage, and 4 when the directory cannot be read.
dotfiles_backup_load() {
    local local_status

    DOTFILES_BACKUP_RUNS=
    DOTFILES_BACKUP_UNEXPECTED=0
    dotfiles_backup_storage_status
    local_status=$?
    case "$local_status" in
        0) ;;
        1) return 0 ;;
        *)
            dotfiles_backup_storage_error
            return 3
            ;;
    esac
    dotfiles_backup_scan || {
        printf 'error: replaced-file copies under %s/dotfiles/replaced could not be read\n' "$DOTFILES_CONFIG_ROOT_LABEL" >&2
        return 4
    }
}

dotfiles_backup_list() {
    local local_name local_count local_bytes

    dotfiles_backup_require_tools || return $?
    dotfiles_backup_load || return $?
    if [ -z "$DOTFILES_BACKUP_RUNS" ]; then
        printf 'No preserved copies.\n'
    else
        printf 'Preserved copies in %s/dotfiles/replaced, newest first:\n' "$DOTFILES_CONFIG_ROOT_LABEL"
        while read -r local_name local_count local_bytes; do
            [ -n "$local_name" ] || continue
            dotfiles_backup_format_run "$local_name" "$local_count" "$local_bytes"
        done <<EOF
${DOTFILES_BACKUP_RUNS}
EOF
    fi
    dotfiles_backup_report_unexpected
}

# Reports the run being deleted and every later run when a signal stops prune.
dotfiles_backup_handle_signal() {
    local local_name

    trap - HUP INT TERM
    if [ -n "${DOTFILES_BACKUP_CURRENT:-}" ]; then
        if [ -e "${DOTFILES_BACKUP_DIRECTORY}/${DOTFILES_BACKUP_CURRENT}" ] ||
            [ -L "${DOTFILES_BACKUP_DIRECTORY}/${DOTFILES_BACKUP_CURRENT}" ]; then
            printf 'Partly deleted: %s\n' "$DOTFILES_BACKUP_CURRENT"
        else
            printf 'Deleted: %s\n' "$DOTFILES_BACKUP_CURRENT"
        fi
    fi
    for local_name in ${DOTFILES_BACKUP_PENDING:-}; do
        printf 'Not deleted: %s\n' "$local_name"
    done
    if [ "${DOTFILES_BACKUP_STARTED:-0}" -eq 0 ]; then
        printf 'error: backup prune was interrupted; nothing was deleted\n' >&2
    else
        printf 'error: backup prune was interrupted\n' >&2
    fi
}

# Deletes the named runs, oldest first, checking each one again just before it
# is removed. Returns 3 when a run became unsafe and 4 when removal failed.
dotfiles_backup_delete_runs() {
    local local_name local_path local_failed

    DOTFILES_BACKUP_PENDING="$*"
    while [ "$#" -gt 0 ]; do
        local_name=$1
        local_path="${DOTFILES_BACKUP_DIRECTORY}/${local_name}"
        if ! dotfiles_backup_storage_status || [ ! -w "$DOTFILES_BACKUP_DIRECTORY" ] ||
            ! dotfiles_backup_run_is_valid "$local_path" ||
            ! dotfiles_backup_run_stats "$local_path" >/dev/null; then
            DOTFILES_BACKUP_PENDING=
            for local_name in "$@"; do
                printf 'Not deleted: %s\n' "$local_name"
            done
            printf 'error: run %s changed or became unsafe before deletion; it was not deleted\n' "$1" >&2
            return 3
        fi
        shift
        DOTFILES_BACKUP_CURRENT=$local_name
        DOTFILES_BACKUP_PENDING="$*"
        DOTFILES_BACKUP_STARTED=1
        local_failed=0
        rm -r -- "$local_path" < /dev/null 2>/dev/null || local_failed=1
        if [ -e "$local_path" ] || [ -L "$local_path" ]; then
            printf 'Partly deleted: %s\n' "$local_name"
            local_failed=1
        else
            printf 'Deleted: %s\n' "$local_name"
        fi
        DOTFILES_BACKUP_CURRENT=
        if [ "$local_failed" -ne 0 ]; then
            DOTFILES_BACKUP_PENDING=
            for local_name in "$@"; do
                printf 'Not deleted: %s\n' "$local_name"
            done
            printf 'error: run %s could not be fully deleted; later runs were not attempted\n' "${local_path##*/}" >&2
            return 4
        fi
    done
    DOTFILES_BACKUP_PENDING=
}

dotfiles_backup_prune() {
    if [ "$#" -ne 2 ]; then
        printf 'error: internal backup prune requires a retention count and confirmation mode\n' >&2
        return 2
    fi

    local local_keep=$1
    local local_yes=$2
    local local_total local_deleted=0
    local local_name local_count local_bytes local_answer=
    local local_candidates=

    case "$local_yes" in 0|1) ;; *) return 2 ;; esac
    dotfiles_backup_require_tools rm || return $?
    DOTFILES_BACKUP_CURRENT=
    DOTFILES_BACKUP_PENDING=
    DOTFILES_BACKUP_STARTED=0
    # A trap that runs inside a redirected function inherits the redirection, so
    # the record goes to copies of the original descriptors.
    exec 3>&1 4>&2
    trap 'dotfiles_backup_handle_signal >&3 2>&4; exit 129' HUP
    trap 'dotfiles_backup_handle_signal >&3 2>&4; exit 130' INT
    trap 'dotfiles_backup_handle_signal >&3 2>&4; exit 143' TERM
    dotfiles_backup_load || return $?

    local_total=$(dotfiles_backup_run_count)
    if [ "$local_total" -eq 0 ]; then
        printf 'No preserved copies.\n'
        dotfiles_backup_report_unexpected
        return 0
    fi
    if [ "$local_total" -le "$local_keep" ]; then
        printf 'Nothing to delete: %s, keeping the newest %s.\n' \
            "$(dotfiles_backup_plural "$local_total" run)" "$local_keep"
        dotfiles_backup_report_unexpected
        return 0
    fi

    printf 'Prune %s/dotfiles/replaced: keep the newest %s of %s.\n' "$DOTFILES_CONFIG_ROOT_LABEL" \
        "$local_keep" "$(dotfiles_backup_plural "$local_total" run)"
    printf 'Runs to delete, oldest first:\n'
    while read -r local_name local_count local_bytes; do
        [ -n "$local_name" ] || continue
        dotfiles_backup_format_run "$local_name" "$local_count" "$local_bytes"
        local_candidates="${local_candidates}${local_candidates:+ }${local_name}"
        local_deleted=$((local_deleted + 1))
    done <<EOF
$(printf '%s\n' "$DOTFILES_BACKUP_RUNS" | LC_ALL=C awk -v keep="$local_keep" 'NF && ++index_ > keep' | LC_ALL=C sort)
EOF
    dotfiles_backup_report_unexpected

    if [ "$local_yes" -eq 0 ]; then
        if [ ! -t 0 ]; then
            printf 'error: non-interactive backup prune requires --yes; nothing was deleted\n' >&2
            return 2
        fi
        printf '\nDelete these runs? Type yes to continue:\n'
        if ! IFS= read -r local_answer || [ "$local_answer" != yes ]; then
            printf 'Cancelled. Nothing was deleted.\n'
            return 0
        fi
    fi

    # shellcheck disable=SC2086 # Valid run names contain no blanks or glob characters.
    dotfiles_backup_delete_runs $local_candidates || return $?
    printf 'Pruned: %s deleted, %s kept.\n' "$(dotfiles_backup_plural "$local_deleted" run)" \
        "$((local_total - local_deleted))"
}

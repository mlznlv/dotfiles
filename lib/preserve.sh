# Source-only preservation of existing target bytes before apply replaces them.
# The caller supplies the canonical plan records and the private base snapshots
# that apply compares with each target immediately before writing it.

dotfiles_preserve_update_count() {
    local local_records=$1
    local local_module local_action local_source local_target local_extra
    local local_count=0

    [ -f "$local_records" ] && [ ! -L "$local_records" ] || return 1
    while IFS=$'\t' read -r local_module local_action local_source local_target local_extra; do
        [ -n "$local_module" ] || continue
        [ "$local_action" != update ] || local_count=$((local_count + 1))
    done < "$local_records"
    printf '%s\n' "$local_count"
}

# Sets DOTFILES_PRESERVE_RUN to a new, empty, user-only directory for this run.
dotfiles_preserve_prepare_run() {
    local local_root
    local local_timestamp

    DOTFILES_PRESERVE_RUN=
    config_require_state_program || return 1
    dotfiles_config_derive_root "" || return 1
    dotfiles_config_prepare_root || return 1
    dotfiles_config_prepare_directory || return 1

    local_root="${DOTFILES_CONFIG_DIRECTORY}/replaced"
    if [ ! -e "$local_root" ] && [ ! -L "$local_root" ]; then
        mkdir "$local_root" || return 1
        chmod 700 "$local_root" || return 1
    fi
    dotfiles_config_real_directory_is_safe "$local_root" || return 1
    [ "$(dotfiles_config_stat_mode "$local_root")" = 700 ] || return 1

    local_timestamp=$(date -u '+%Y%m%dT%H%M%SZ') || return 1
    DOTFILES_PRESERVE_RUN=$(mktemp -d "${local_root}/${local_timestamp}.XXXXXX") || return 1
    chmod 700 "$DOTFILES_PRESERVE_RUN"
}

# Copies every update target's snapshot, or fails before any target is replaced.
# A failed run keeps its incomplete directory; nothing here deletes a copy.
dotfiles_preserve_replaced() {
    if [ "$#" -ne 2 ]; then
        return 1
    fi

    local local_records=$1
    local local_bases=$2
    local local_count
    local local_index=0
    local local_module local_action local_source local_target local_extra
    local local_copy
    local local_noun=files

    local_count=$(dotfiles_preserve_update_count "$local_records") || return 1
    [ "$local_count" -gt 0 ] || return 0

    umask 077
    dotfiles_preserve_prepare_run || return 1
    while IFS=$'\t' read -r local_module local_action local_source local_target local_extra; do
        [ -n "$local_module" ] || continue
        # Snapshots are numbered by record, so create records also count.
        local_index=$((local_index + 1))
        [ "$local_action" = update ] || continue
        local_copy="${DOTFILES_PRESERVE_RUN}/${local_target}"
        mkdir -p -- "$(dirname -- "$local_copy")" || return 1
        cp -- "${local_bases}/${local_index}" "$local_copy" || return 1
        chmod 600 "$local_copy" || return 1
        cmp -s "${local_bases}/${local_index}" "$local_copy" || return 1
    done < "$local_records"

    [ "$local_count" -ne 1 ] || local_noun=file
    printf 'Preserved: %s %s in %s/dotfiles/replaced/%s\n' "$local_count" "$local_noun" \
        "$DOTFILES_CONFIG_ROOT_LABEL" "${DOTFILES_PRESERVE_RUN##*/}"
}

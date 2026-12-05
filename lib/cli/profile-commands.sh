# Source-only saved-profile command adapters: composition, save, and inspect.

# Expands a validated curated base to its requested roots followed by additions,
# keeping the first occurrence. Dependencies are never added.
profile_compose_modules() {
    local profile=$1
    local modules=$2
    local additional=$3
    local record
    local line
    local item
    local combined=
    local -a items=()

    if [ -n "$profile" ]; then
        record=$(run_catalog show_profile "" 0 "$profile") || return $?
        while IFS= read -r line; do
            case "$line" in
                'modules: '*) modules=${line#'modules: '} ;;
            esac
        done <<< "$record"
    fi
    IFS=, read -r -a items <<< "${modules}${additional:+,$additional}"
    for item in "${items[@]}"; do
        case ",${combined}," in
            *",${item},"*) ;;
            *) combined="${combined}${combined:+,}${item}" ;;
        esac
    done
    DOTFILES_PROFILE_COMPOSED_MODULES=$combined
}

profile_save_command() {
    local name
    local platform
    local resolved

    [ "$#" -gt 0 ] || usage_error "profile save requires a name"
    case "$1" in -h|--help) usage; return 0 ;; esac
    name=$1
    shift
    config_require_saved_profile_name "$name" || return $?
    parse_consuming_selection_options "profile save" 0 "$@"
    [ "$DOTFILES_SELECTION_HELP" -eq 0 ] || return 0
    platform=$DOTFILES_SELECTION_PLATFORM
    if [ -z "$platform" ]; then
        platform=$(detect_platform) || return $?
    fi
    validate_platform "$platform" || return $?

    # Reads active state only when no explicit base was given.
    dotfiles_effective_selection "$DOTFILES_SELECTION_EXPLICIT_BASE" \
        "$DOTFILES_SELECTION_PROFILE" "$DOTFILES_SELECTION_MODULES" \
        "$DOTFILES_SELECTION_ADDITIONAL" "$platform" || return $?
    # Validates intent (including explicit duplicates) and the whole base.
    config_resolve_selection "$DOTFILES_EFFECTIVE_PROFILE" "$DOTFILES_EFFECTIVE_MODULES" \
        "$DOTFILES_EFFECTIVE_ADDITIONAL" "$platform" || return $?
    profile_compose_modules "$DOTFILES_EFFECTIVE_PROFILE" "$DOTFILES_EFFECTIVE_MODULES" \
        "$DOTFILES_EFFECTIVE_ADDITIONAL" || return $?
    # The snapshot itself must resolve before anything is published.
    resolved=$(run_catalog resolve "$platform" 0 "" "" "$DOTFILES_PROFILE_COMPOSED_MODULES" "") || return $?
    [ -n "$resolved" ] || {
        printf 'error: saved profile composition resolved to no modules\n' >&2
        return 3
    }

    dotfiles_saved_profile_publish "$name" "$DOTFILES_PROFILE_COMPOSED_MODULES" || return $?
    printf 'Saved profile %s: %s\n' "$DOTFILES_SAVED_PROFILE_RESULT" "$name"
    printf 'Local selection: unchanged.\n'
    printf 'Managed home configuration: unchanged.\n'
}

profile_inspect_command() {
    local name
    local platform=
    local platform_seen=0
    local resolved_module
    local output

    [ "$#" -gt 0 ] || usage_error "profile inspect requires a name"
    case "$1" in -h|--help) usage; return 0 ;; esac
    name=$1
    shift
    config_require_saved_profile_name "$name" || return $?
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --platform)
                shift
                [ "$#" -gt 0 ] || usage_error "--platform requires a value"
                case "$1" in ""|--*) usage_error "--platform requires a value" ;; esac
                [ "$platform_seen" -eq 0 ] || usage_error "--platform may be specified only once"
                platform_seen=1
                platform=$1
                ;;
            -h|--help) usage; return 0 ;;
            *) usage_error "unknown profile inspect option" ;;
        esac
        shift
    done
    if [ -z "$platform" ]; then
        platform=$(detect_platform) || return $?
    fi
    validate_platform "$platform" || return $?
    dotfiles_saved_profile_load "$name" "$platform" || return $?

    output=$(
        printf 'Saved profile: %s\n' "$name"
        printf 'Requested modules: %s\n' "$DOTFILES_SAVED_PROFILE_MODULES"
        printf 'Resolved modules for %s:\n' "$platform"
        while IFS= read -r resolved_module; do
            [ -n "$resolved_module" ] || continue
            printf '  %s\n' "$resolved_module"
        done <<< "$DOTFILES_SAVED_PROFILE_RESOLVED"
    ) || return 4
    printf '%s\n' "$output"
}

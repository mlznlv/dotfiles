# Source-only saved-profile command adapters: composition, save, inspect, and transfer.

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
    profile_report_publication "$name"
}

profile_report_publication() {
    printf 'Saved profile %s: %s\n' "$DOTFILES_SAVED_PROFILE_RESULT" "$1"
    printf 'Local selection: unchanged.\n'
    printf 'Managed home configuration: unchanged.\n'
}

# Parses "<name> [--platform macos|debian]" for the named subcommand and sets
# DOTFILES_PROFILE_NAME, _PLATFORM (validated or detected), and _HELP.
profile_parse_named_arguments() {
    local subcommand=$1
    local platform=
    local platform_seen=0

    shift
    DOTFILES_PROFILE_HELP=0
    [ "$#" -gt 0 ] || usage_error "profile ${subcommand} requires a name"
    case "$1" in -h|--help) usage; DOTFILES_PROFILE_HELP=1; return 0 ;; esac
    DOTFILES_PROFILE_NAME=$1
    shift
    config_require_saved_profile_name "$DOTFILES_PROFILE_NAME" || return $?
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
            -h|--help) usage; DOTFILES_PROFILE_HELP=1; return 0 ;;
            *) usage_error "unknown profile ${subcommand} option" ;;
        esac
        shift
    done
    if [ -z "$platform" ]; then
        platform=$(detect_platform) || return $?
    fi
    validate_platform "$platform" || return $?
    DOTFILES_PROFILE_PLATFORM=$platform
}

profile_inspect_command() {
    local name
    local platform
    local resolved_module
    local output

    profile_parse_named_arguments inspect "$@" || return $?
    [ "$DOTFILES_PROFILE_HELP" -eq 0 ] || return 0
    name=$DOTFILES_PROFILE_NAME
    platform=$DOTFILES_PROFILE_PLATFORM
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

profile_export_command() {
    profile_parse_named_arguments export "$@" || return $?
    [ "$DOTFILES_PROFILE_HELP" -eq 0 ] || return 0
    dotfiles_saved_profile_load "$DOTFILES_PROFILE_NAME" "$DOTFILES_PROFILE_PLATFORM" || return $?

    # Emit the verified read buffer, less its sentinel, without a second read.
    printf '%s' "${DOTFILES_SAVED_PROFILE_RAW%x}" 2>/dev/null || {
        printf 'error: saved profile export could not be written\n' >&2
        return 4
    }
}

profile_import_command() {
    local name

    profile_parse_named_arguments import "$@" || return $?
    [ "$DOTFILES_PROFILE_HELP" -eq 0 ] || return 0
    name=$DOTFILES_PROFILE_NAME
    if [ -t 0 ]; then
        printf 'error: profile import reads redirected or piped input, not a terminal\n' >&2
        printf 'Usage: dotfiles profile import %s < <file>\n' "$name" >&2
        return 2
    fi

    dotfiles_saved_profile_accept_input "$name" "$DOTFILES_PROFILE_PLATFORM" || return $?
    # Rebuilds exactly the validated bytes from the accepted module list.
    dotfiles_saved_profile_publish "$name" "$DOTFILES_SAVED_PROFILE_MODULES" || return $?
    profile_report_publication "$name"
}

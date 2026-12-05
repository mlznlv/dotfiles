# Source-only canonical schema-1 saved-profile names, serialization, and parsing.

dotfiles_saved_profile_name_is_valid() {
    local name=$1
    local LC_ALL=C

    [ "${#name}" -le 64 ] || return 1
    [[ $name =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]
}

# Sets DOTFILES_SAVED_PROFILE_BODY (without its final newline) from a validated
# comma-separated module list, enforcing both format bounds.
dotfiles_saved_profile_build_body() {
    local modules=$1
    local LC_ALL=C
    local -a items=()

    dotfiles_config_list_is_valid "$modules" 0 || return 1
    IFS=, read -r -a items <<< "$modules"
    [ "${#items[@]}" -le 128 ] || return 1
    dotfiles_config_format_array "$modules"
    DOTFILES_SAVED_PROFILE_BODY="schema = 1

[profile]
modules = ${DOTFILES_CONFIG_ARRAY}"
    [ "$((${#DOTFILES_SAVED_PROFILE_BODY} + 1))" -le 16384 ]
}

# raw is the file content followed by one "x" sentinel, so trailing newlines
# survive command substitution. size is the on-disk byte count: a shortfall in
# raw means the shell dropped a NUL byte.
dotfiles_saved_profile_parse_raw() {
    local raw=$1
    local size=$2
    local prefix
    local rest
    local line
    local modules
    local LC_ALL=C

    [ "${#raw}" -eq "$((size + 1))" ] || return 1
    line=${raw%%$'\n'*}
    if [[ $line =~ ^schema\ =\ [0-9]+$ ]] && [ "$line" != 'schema = 1' ]; then
        return 5
    fi
    # Quote the prefix expansion so "[profile]" is not a bracket pattern.
    prefix=$'schema = 1\n\n[profile]\nmodules = '
    rest=${raw#"$prefix"}
    [ "$rest" != "$raw" ] || return 1
    line=${rest%%$'\n'*}
    dotfiles_config_parse_array "$line" || return 1
    modules=$DOTFILES_CONFIG_PARSED_ARRAY
    dotfiles_saved_profile_build_body "$modules" || return 1
    [ "$raw" = "${DOTFILES_SAVED_PROFILE_BODY}"$'\nx' ] || return 1
    DOTFILES_SAVED_PROFILE_MODULES=$modules
}

#!/usr/bin/env bash

# Saved profile regressions (ADR 0013): format, composition, storage safety,
# create-only publication, signals, inspection, and activation by copy.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
TEST_PARENT=$(CDPATH= cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
TEST_ROOT=$(mktemp -d "${TEST_PARENT%/}/dotfiles-saved-profile-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TEST_ROOT"' EXIT

CLI="${PROJECT_ROOT}/bin/dotfiles"
# shellcheck source=../bin/dotfiles
source "$CLI"
# shellcheck source=../lib/config-state.sh
source "${PROJECT_ROOT}/lib/config-state.sh"
# shellcheck source=../lib/saved-profile.sh
source "${PROJECT_ROOT}/lib/saved-profile.sh" || exit 1

checks=0
failures=0
STATUS=0
OUTPUT=
HOME_ROOT="${TEST_ROOT}/home"
PROBE_BIN="${TEST_ROOT}/probe-bin"
PROBE_LOG="${TEST_ROOT}/probe.log"
CHEZMOI_PROBE="${TEST_ROOT}/chezmoi-probe"
REAL_CHEZMOI=$(command -v chezmoi) || exit 1
mkdir -p "$HOME_ROOT" "$PROBE_BIN"
: > "$PROBE_LOG"
for probe in brew mise apt apt-get sudo curl wget git zsh starship vim nano less open; do
    printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$0" >> "$PROBE_LOG"' 'exit 97' > "$PROBE_BIN/$probe"
    chmod +x "$PROBE_BIN/$probe"
done
printf '%s\n' '#!/bin/sh' \
    'case " $* " in *" execute-template "*) exec "$REAL_CHEZMOI" "$@" ;; esac' \
    'printf "chezmoi %s\n" "$*" >> "$PROBE_LOG"' 'exit 97' > "$CHEZMOI_PROBE"
chmod +x "$CHEZMOI_PROBE"
export PROBE_LOG REAL_CHEZMOI
export HOME=$HOME_ROOT
export PATH="${PROBE_BIN}:/usr/bin:/bin"
export DOTFILES_CHEZMOI_BIN=$CHEZMOI_PROBE
CHEZMOI_BIN=$CHEZMOI_PROBE
export DOTFILES_CONFIG_TEST_SKIP_SYNC=1

pass() { checks=$((checks + 1)); }
fail() {
    checks=$((checks + 1))
    failures=$((failures + 1))
    printf 'FAIL: %s\n  status=%s output=%s\n' "$1" "$STATUS" "$OUTPUT" >&2
}
check_status() { if [ "$STATUS" -eq "$2" ]; then pass; else fail "$1 (expected $2)"; fi; }
check_equal() { if [ "$2" = "$3" ]; then pass; else fail "$1: [$2] != [$3]"; fi; }
check_contains() { case "$OUTPUT" in *"$2"*) pass ;; *) fail "$1" ;; esac; }
check_lacks() { case "$OUTPUT" in *"$2"*) fail "$1" ;; *) pass ;; esac; }
check_absent() { if [ ! -e "$2" ] && [ ! -L "$2" ]; then pass; else fail "$1"; fi; }

body_for() {
    local list=$1
    printf 'schema = 1\n\n[profile]\nmodules = ["%s"]' "${list//,/\", \"}"
}
check_profile_bytes() {
    if body_for "$3" | { cat; printf '\n'; } | cmp -s - "$2"; then pass; else fail "$1"; fi
}
check_no_debris() {
    local found
    found=$(find "$2" \( -name '.profile.tmp.*' -o -name profiles.lock \) -print 2>/dev/null)
    check_equal "$1 leaves no temporary file or lock" "$found" ''
}
run_cli() {
    local root=$1
    shift
    OUTPUT=$(XDG_CONFIG_HOME="$root" "$CLI" "$@" 2>&1)
    STATUS=$?
}
publish() {
    OUTPUT=$(dotfiles_saved_profile_publish_internal "$@" 2>&1)
    STATUS=$?
}
new_root() {
    local root="${TEST_ROOT}/$1"
    mkdir -p "$root"
    chmod 700 "$root"
    printf '%s\n' "$root"
}
seed_profile() {
    local root=$1 name=$2
    mkdir -p "$root/dotfiles/profiles"
    chmod 700 "$root/dotfiles" "$root/dotfiles/profiles"
    cat > "$root/dotfiles/profiles/$name.toml"
    chmod 600 "$root/dotfiles/profiles/$name.toml"
}
tree_snapshot() {
    find "$1" -print | LC_ALL=C sort | while IFS= read -r entry; do
        printf '%s %s ' "$entry" "$(dotfiles_config_stat_mode "$entry")"
        if [ -f "$entry" ]; then cksum < "$entry"; else printf '\n'; fi
    done
}

CURATED=shell.zsh,shell.zsh.autosuggestions,prompt.starship

# Composition and exact canonical bytes.
ROOT=$(new_root compose)
run_cli "$ROOT" profile save daily --profile shell.minimal --platform debian
check_status 'curated save succeeds' 0
check_contains 'curated save reports creation' 'Saved profile created: daily'
check_profile_bytes 'curated save writes exact canonical bytes' "$ROOT/dotfiles/profiles/daily.toml" "$CURATED"
check_equal 'saved profile mode' "$(dotfiles_config_stat_mode "$ROOT/dotfiles/profiles/daily.toml")" 600
check_equal 'profile directory mode' "$(dotfiles_config_stat_mode "$ROOT/dotfiles/profiles")" 700
check_absent 'saving never selects' "$ROOT/dotfiles/active-selection.toml"
check_no_debris 'successful save' "$ROOT/dotfiles"
run_cli "$ROOT" profile save daily --profile shell.minimal --platform debian
check_status 'identical retry succeeds' 0
check_contains 'identical retry is unchanged' 'Saved profile unchanged: daily'
run_cli "$ROOT" profile save daily --modules prompt.starship --platform debian
check_status 'different bytes collide' 3
check_profile_bytes 'collision preserves bytes' "$ROOT/dotfiles/profiles/daily.toml" "$CURATED"
run_cli "$ROOT" profile save overlap --profile shell.minimal --add shell.zsh --platform macos
check_status 'curated overlap succeeds' 0
check_profile_bytes 'overlap keeps first occurrence' "$ROOT/dotfiles/profiles/overlap.toml" "$CURATED"
run_cli "$ROOT" profile save narrow --modules shell.zsh.autosuggestions --platform debian
check_profile_bytes 'dependencies are not flattened' "$ROOT/dotfiles/profiles/narrow.toml" shell.zsh.autosuggestions
run_cli "$ROOT" profile save ordered --modules prompt.starship --add shell.zsh --platform debian
check_profile_bytes 'additions follow the base' "$ROOT/dotfiles/profiles/ordered.toml" prompt.starship,shell.zsh
for args in '--modules shell.zsh,shell.zsh' '--modules shell.zsh --add shell.zsh' \
    '--profile shell.minimal --add shell.zsh,shell.zsh' '--modules no.such' '--profile no.such'; do
    # shellcheck disable=SC2086
    run_cli "$ROOT" profile save rejected $args --platform debian
    check_status "invalid composition fails: $args" 3
    check_absent "invalid composition publishes nothing: $args" "$ROOT/dotfiles/profiles/rejected.toml"
done

# Syntax, names, and platform.
for args in 'save' 'save Bad' 'save a--b' 'save -a' 'save a-' 'save a_b' 'save ../x' \
    'save ok extra' 'save ok --force' 'save ok --add' 'save ok --modules a.b --profile a.b' \
    'save ok --platform debian --platform debian' 'inspect' 'inspect Bad' 'inspect ok extra' \
    'inspect ok --modules a.b'; do
    # shellcheck disable=SC2086
    run_cli "$ROOT" profile $args
    check_status "syntax rejected: $args" 2
done
LONG_NAME=$(printf '%064d' 0)
run_cli "$ROOT" profile save "$LONG_NAME" --modules shell.zsh --platform debian
check_status '64-byte name is accepted' 0
run_cli "$ROOT" profile save "${LONG_NAME}0" --modules shell.zsh --platform debian
check_status '65-byte name is rejected' 2
run_cli "$ROOT" profile save ok --modules shell.zsh --platform windows
check_status 'unsupported platform is status 3' 3
run_cli "$ROOT" module save ok
check_status 'module has no save subcommand' 2

# Explicit bases bypass active state; the implicit base reads it unchanged.
ROOT=$(new_root active)
run_cli "$ROOT" profile save implicit --platform debian
check_status 'missing active selection fails' 3
check_absent 'missing active selection publishes nothing' "$ROOT/dotfiles/profiles/implicit.toml"
mkdir -p "$ROOT/dotfiles"
chmod 700 "$ROOT/dotfiles"
printf 'private-garbage\n' > "$ROOT/dotfiles/active-selection.toml"
chmod 600 "$ROOT/dotfiles/active-selection.toml"
run_cli "$ROOT" profile save explicit --modules shell.zsh --platform debian
check_status 'explicit modules bypass invalid state' 0
run_cli "$ROOT" profile save curated --profile shell.minimal --platform debian
check_status 'explicit profile bypasses invalid state' 0
run_cli "$ROOT" profile save implicit --platform debian
check_status 'invalid active selection fails' 3
check_lacks 'invalid state contents stay private' private-garbage
rm "$ROOT/dotfiles/active-selection.toml"
run_cli "$ROOT" config set --modules shell.zsh --add prompt.starship --platform debian
ACTIVE_BEFORE=$(cksum < "$ROOT/dotfiles/active-selection.toml")
run_cli "$ROOT" profile save implicit --add shell.zsh.autosuggestions --platform debian
check_status 'active source save succeeds' 0
check_profile_bytes 'active source order' "$ROOT/dotfiles/profiles/implicit.toml" \
    shell.zsh,prompt.starship,shell.zsh.autosuggestions
check_equal 'save leaves active selection unchanged' \
    "$(cksum < "$ROOT/dotfiles/active-selection.toml")" "$ACTIVE_BEFORE"
run_cli "$ROOT" profile save implicit-dup --add prompt.starship --platform debian
check_status 'duplicate of an active addition fails' 3

# Inspection is exact and read-only.
ROOT=$(new_root inspect)
run_cli "$ROOT" profile save narrow --modules shell.zsh.autosuggestions --platform debian
BEFORE=$(tree_snapshot "$ROOT")
run_cli "$ROOT" profile inspect narrow --platform debian
check_status 'inspect succeeds' 0
check_equal 'inspect output is exact' "$OUTPUT" 'Saved profile: narrow
Requested modules: shell.zsh.autosuggestions
Resolved modules for debian:
  shell.zsh
  shell.zsh.autosuggestions'
check_equal 'inspect does not mutate' "$(tree_snapshot "$ROOT")" "$BEFORE"
run_cli "$ROOT" profile inspect absent --platform debian
check_status 'missing profile is status 3' 3
run_cli "${TEST_ROOT}/never-created" profile inspect absent --platform debian
check_status 'missing root is status 3' 3
check_absent 'inspect creates no root' "${TEST_ROOT}/never-created"
body_for private.unknown | { cat; printf '\n'; } | seed_profile "$ROOT" drifted
run_cli "$ROOT" profile inspect drifted --platform debian
check_status 'unknown saved module is status 3' 3
check_lacks 'saved contents stay private' private.unknown
check_lacks 'private root stays hidden' "$ROOT"

# Format, bounds, NUL, and non-canonical input.
ROOT=$(new_root format)
reject_bytes() {
    printf "$2" | seed_profile "$ROOT" bad
    run_cli "$ROOT" profile inspect bad --platform debian
    check_status "rejects $1" 3
    check_lacks "$1 prints no success output" 'Requested modules:'
}
HEAD='schema = 1\n\n[profile]\n'
LINE='modules = ["shell.zsh"]'
reject_bytes 'empty file' ''
reject_bytes 'missing newline' "${HEAD}${LINE}"
reject_bytes 'extra newline' "${HEAD}${LINE}\n\n"
reject_bytes 'trailing NUL' "${HEAD}${LINE}\n\0"
reject_bytes 'NUL for final newline' "${HEAD}${LINE}\0"
reject_bytes 'embedded NUL' "${HEAD}modules = [\"shell\0.zsh\"]\n"
reject_bytes 'empty list' "${HEAD}modules = []\n"
reject_bytes 'duplicate module' "${HEAD}modules = [\"shell.zsh\", \"shell.zsh\"]\n"
reject_bytes 'tight list spacing' "${HEAD}modules = [\"shell.zsh\",\"prompt.starship\"]\n"
reject_bytes 'unknown key' "${HEAD}${LINE}\nname = \"x\"\n"
reject_bytes 'unknown table' "schema = 1\n\n[other]\n${LINE}\n"
reject_bytes 'command substitution' "${HEAD}modules = [\"\$(touch ${TEST_ROOT}/executed)\"]\n"
check_absent 'payload is never executed' "${TEST_ROOT}/executed"
reject_bytes 'carriage returns' 'schema = 1\r\n\r\n[profile]\r\nmodules = ["shell.zsh"]\r\n'
reject_bytes 'future schema' 'schema = 2\n\nanything\n'
check_contains 'future schema has a distinct diagnostic' 'unsupported saved profile schema'

numbered_modules() {
    local count=$1 index list=
    for ((index = 1; index <= count; index++)); do list="${list}${list:+,}a.m${index}"; done
    printf '%s\n' "$list"
}
sized_identifier() {
    local size=$1 overhead filler
    overhead=$({ body_for a.; printf '\n'; } | wc -c)
    filler=$(printf "%0$((size - overhead))d" 0)
    printf 'a.m%s\n' "${filler#0}"
}
read_bound() {
    { body_for "$2"; printf '\n'; } | seed_profile "$ROOT" bound
    OUTPUT=$(dotfiles_saved_profile_initialize_read "$ROOT" bound 2>&1 &&
        dotfiles_saved_profile_read_file 2>&1)
    STATUS=$?
    check_status "$1" "$3"
}
read_bound '128 modules are accepted' "$(numbered_modules 128)" 0
read_bound '129 modules are rejected' "$(numbered_modules 129)" 3
EXACT=$(sized_identifier 16384)
read_bound '16384 bytes are accepted' "$EXACT" 0
check_equal 'bound fixture is exact' "$(($(wc -c < "$ROOT/dotfiles/profiles/bound.toml")))" 16384
read_bound '16385 bytes are rejected' "${EXACT}0" 3

# Unsafe storage is refused and preserved, never repaired.
ROOT=$(new_root unsafe)
mkdir -p "$ROOT/dotfiles/profiles" "$ROOT/elsewhere"
chmod 700 "$ROOT/dotfiles" "$ROOT/dotfiles/profiles"
mkdir "$ROOT/dotfiles/profiles/dir.toml"
{ body_for shell.zsh; printf '\n'; } > "$ROOT/elsewhere/real"
chmod 600 "$ROOT/elsewhere/real"
ln -s "$ROOT/elsewhere/real" "$ROOT/dotfiles/profiles/link.toml"
{ body_for shell.zsh; printf '\n'; } | seed_profile "$ROOT" open-mode
chmod 644 "$ROOT/dotfiles/profiles/open-mode.toml"
printf 'junk\n' | seed_profile "$ROOT" junk
mkfifo "$ROOT/dotfiles/profiles/fifo.toml"
for name in dir link open-mode junk fifo; do
    run_cli "$ROOT" profile save "$name" --modules shell.zsh --platform debian
    check_status "save refuses $name destination" 3
    run_cli "$ROOT" profile inspect "$name" --platform debian
    check_status "inspect refuses $name destination" 3
done
check_equal 'unsafe mode is not repaired' "$(dotfiles_config_stat_mode "$ROOT/dotfiles/profiles/open-mode.toml")" 644
if [ -L "$ROOT/dotfiles/profiles/link.toml" ] && [ -d "$ROOT/dotfiles/profiles/dir.toml" ]; then
    pass
else
    fail 'unsafe destinations are preserved'
fi
mkdir "$ROOT/dotfiles/profiles.lock"
run_cli "$ROOT" profile save fresh --modules shell.zsh --platform debian
check_status 'held lock is status 3' 3
check_contains 'held lock names the profile lock' 'dotfiles/profiles.lock'
if [ -d "$ROOT/dotfiles/profiles.lock" ]; then pass; else fail 'held lock is preserved'; fi
rmdir "$ROOT/dotfiles/profiles.lock"
chmod 755 "$ROOT/dotfiles/profiles"
run_cli "$ROOT" profile save fresh --modules shell.zsh --platform debian
check_status 'unsafe profile directory mode is refused' 3
rm -rf "$ROOT/dotfiles/profiles"
ln -s "$ROOT/elsewhere" "$ROOT/dotfiles/profiles"
run_cli "$ROOT" profile save fresh --modules shell.zsh --platform debian
check_status 'symlinked profile directory is refused' 3
check_absent 'symlinked directory receives nothing' "$ROOT/elsewhere/fresh.toml"
run_cli "${PROJECT_ROOT}/inside" profile save fresh --modules shell.zsh --platform debian
check_status 'storage inside the repository is refused' 3
check_absent 'repository stays untouched' "${PROJECT_ROOT}/inside"

# Publication failures and signals on both sides of the commit point.
hook_fail() { return 1; }
hook_hup() { sh -c 'kill -HUP "$PPID"'; }
hook_int() { sh -c 'kill -INT "$PPID"'; }
hook_term() { sh -c 'kill -TERM "$PPID"'; }
hook_other_file() { printf 'external\n' > "$HOOK_DESTINATION"; }
hook_directory() { mkdir "$HOOK_DESTINATION"; }
hook_directory_link() { ln -s "$HOOK_TARGET" "$HOOK_DESTINATION"; }

injected() {
    local label=$1 key=$2 hook=$3 status=$4 published=$5 root
    root=$(new_root "inject-${label// /-}")
    eval "DOTFILES_CONFIG_TEST_${key}=${hook}"
    publish "$root" daily shell.zsh
    unset "DOTFILES_CONFIG_TEST_${key}"
    check_status "$label status" "$status"
    if [ "$published" -eq 1 ]; then
        check_profile_bytes "$label keeps the committed profile" "$root/dotfiles/profiles/daily.toml" shell.zsh
    else
        check_absent "$label publishes nothing" "$root/dotfiles/profiles/daily.toml"
    fi
    check_no_debris "$label" "$root/dotfiles"
}
injected 'temp write failure' AFTER_TEMP_WRITE hook_fail 4 0
injected 'file flush failure' FILE_FLUSH hook_fail 4 0
injected 'HUP after temp write' AFTER_TEMP_WRITE hook_hup 129 0
injected 'INT during file flush' FILE_FLUSH hook_int 130 0
injected 'TERM before link' BEFORE_LINK hook_term 143 0
injected 'TERM after link' AFTER_LINK hook_term 143 1
injected 'INT during directory flush' DIRECTORY_FLUSH hook_int 130 1
injected 'directory flush failure' DIRECTORY_FLUSH hook_fail 4 1
check_contains 'uncertain publication points to inspect' 'dotfiles profile inspect'
hook_term_then_fail() { hook_term; return 1; }
for key in AFTER_LINK DIRECTORY_FLUSH; do
    injected "TERM with failure at $key" "$key" hook_term_then_fail 4 1
    check_contains "TERM with failure at $key points to inspect" 'dotfiles profile inspect daily'
done

for kind in other_file directory directory_link; do
    ROOT=$(new_root "late-$kind")
    HOOK_DESTINATION="$ROOT/dotfiles/profiles/daily.toml"
    HOOK_TARGET=$(new_root "late-target-$kind")
    DOTFILES_CONFIG_TEST_BEFORE_LINK="hook_$kind"
    publish "$ROOT" daily shell.zsh
    unset DOTFILES_CONFIG_TEST_BEFORE_LINK
    check_status "late $kind destination is a collision" 3
    check_equal "late $kind receives nothing inside" \
        "$(find "$HOOK_TARGET" "$HOOK_DESTINATION/" -mindepth 1 2>/dev/null)" ''
    check_no_debris "late $kind" "$ROOT/dotfiles"
done

# Concurrent equal and different writers: one holder, immediate refusal, retry.
hook_hold_lock() {
    local attempt
    for ((attempt = 0; attempt < 1000; attempt++)); do
        [ -e "$RELEASE_FILE" ] && return 0
        sleep 0.01
    done
    return 1
}
ROOT=$(new_root concurrent)
RELEASE_FILE="${TEST_ROOT}/release"
DOTFILES_CONFIG_TEST_AFTER_LOCK=hook_hold_lock
dotfiles_saved_profile_publish_internal "$ROOT" daily shell.zsh > "${TEST_ROOT}/first.out" 2>&1 &
FIRST_PID=$!
for ((attempt = 0; attempt < 1000; attempt++)); do
    [ -d "$ROOT/dotfiles/profiles.lock" ] && break
    sleep 0.01
done
unset DOTFILES_CONFIG_TEST_AFTER_LOCK
publish "$ROOT" daily shell.zsh
check_status 'concurrent equal writer fails on the lock' 3
publish "$ROOT" daily prompt.starship
check_status 'concurrent different writer fails on the lock' 3
touch "$RELEASE_FILE"
wait "$FIRST_PID"
STATUS=$?
check_status 'lock holder completes' 0
publish "$ROOT" daily shell.zsh
check_equal 'equal retry is unchanged' "$STATUS:$OUTPUT" '0:unchanged'
publish "$ROOT" daily prompt.starship
check_status 'different retry collides' 3
check_profile_bytes 'writers never overwrite' "$ROOT/dotfiles/profiles/daily.toml" shell.zsh
check_no_debris 'concurrent writers' "$ROOT/dotfiles"

# Activation copies the module list and keeps no reference.
ROOT=$(new_root activate)
run_cli "$ROOT" profile save daily --modules prompt.starship,shell.zsh --platform debian
run_cli "$ROOT" config set --saved daily --platform debian
check_status 'config set --saved succeeds' 0
check_contains 'activation prints the proposal' 'Base: modules prompt.starship,shell.zsh'
EXPECTED='schema = 1

[selection]
modules = ["prompt.starship", "shell.zsh"]
additional_modules = []'
check_equal 'activation copies modules' "$(cat "$ROOT/dotfiles/active-selection.toml")" "$EXPECTED"
rm "$ROOT/dotfiles/profiles/daily.toml"
run_cli "$ROOT" config inspect --platform debian
check_status 'active copy survives profile removal' 0
ACTIVE_BEFORE=$(cksum < "$ROOT/dotfiles/active-selection.toml")
run_cli "$ROOT" config set --saved daily --platform debian
check_status 'missing saved profile fails activation' 3
check_equal 'failed activation preserves selection' \
    "$(cksum < "$ROOT/dotfiles/active-selection.toml")" "$ACTIVE_BEFORE"
for args in '--saved Bad' '--saved a --saved a' '--saved a --profile shell.minimal' \
    '--saved a --modules shell.zsh' '--saved a --add shell.zsh' '--saved'; do
    # shellcheck disable=SC2086
    run_cli "$ROOT" config set $args --platform debian
    check_status "activation syntax rejected: $args" 2
done
run_cli "$ROOT" resolve --saved daily
check_status 'consumers gain no saved selector' 2

OUTPUT=$(cat "$PROBE_LOG")
check_equal 'no provider, network, editor, or apply call occurs' "$OUTPUT" ''
check_equal 'managed HOME stays untouched' "$(find "$HOME_ROOT" -mindepth 1)" ''

printf '%s saved-profile checks, %s failures\n' "$checks" "$failures"
[ "$failures" -eq 0 ]

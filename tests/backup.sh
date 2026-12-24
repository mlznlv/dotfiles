#!/usr/bin/env bash

# Replaced-file copy regressions (ADR 0023): exact listing, syntax before state,
# confirmation, retention, the deletion boundary, partial failure, signals, and
# privacy. Runs are made by hand below a private XDG_CONFIG_HOME.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
TEST_PARENT=$(CDPATH= cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
TEST_ROOT=$(mktemp -d "${TEST_PARENT%/}/dotfiles-backup-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TEST_ROOT"' EXIT

CLI="${PROJECT_ROOT}/bin/dotfiles"
PTY_CONFIRM="${PROJECT_ROOT}/tests/helpers/pty-confirm.py"
PYTHON_BIN=$(command -v python3) || exit 1
CONFIG="${TEST_ROOT}/config"
REPLACED="${CONFIG}/dotfiles/replaced"
OUTSIDE="${TEST_ROOT}/outside"
PROBE_BIN="${TEST_ROOT}/probe-bin"
RM_BIN="${TEST_ROOT}/rm-bin"
PROBE_LOG="${TEST_ROOT}/probe.log"
mkdir -p "${TEST_ROOT}/home" "${TEST_ROOT}/tmp" "$PROBE_BIN" "$RM_BIN" "$OUTSIDE"
: > "$PROBE_LOG"
for probe in brew mise apt apt-get sudo doas curl wget git chezmoi zsh less more open xdg-open vim nano diff; do
    printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$0" >> "$PROBE_LOG"' 'exit 97' > "${PROBE_BIN}/${probe}"
    chmod +x "${PROBE_BIN}/${probe}"
done
ln -s "${PROJECT_ROOT}/tests/helpers/backup-rm-probe.sh" "${RM_BIN}/rm"
printf 'outside marker\n' > "${OUTSIDE}/marker"
export PROBE_LOG
export HOME="${TEST_ROOT}/home"
export XDG_CONFIG_HOME=$CONFIG
export PATH="${PROBE_BIN}:/usr/bin:/bin"
export DOTFILES_CHEZMOI_BIN="${PROBE_BIN}/chezmoi"
export TMPDIR="${TEST_ROOT}/tmp"
export DOTFILES_PTY_CONFIRM_PROMPT='Delete these runs? Type yes to continue:'
export PYTHONDONTWRITEBYTECODE=1
umask 077

R1=20260101T010101Z.aaaaaa
R2=20260102T020202Z.Bb2bb2
R3=20260103T030303Z.c3c3c3
R4=20260104T040404Z.DDDDDD
LINE1="  ${R1}  2026-01-01 01:01:01 UTC  2 files, 44 bytes"
LINE2="  ${R2}  2026-01-02 02:02:02 UTC  3 files, 50 bytes"
LINE3="  ${R3}  2026-01-03 03:03:03 UTC  2 files, 44 bytes"
LINE4="  ${R4}  2026-01-04 04:04:04 UTC  2 files, 44 bytes"
SYNTAX='Run dotfiles help for usage.'

checks=0
failures=0
STATUS=0
STDOUT=
STDERR=
OUTPUT=
pass() { checks=$((checks + 1)); }
fail() {
    checks=$((checks + 1))
    failures=$((failures + 1))
    printf 'FAIL: %s\n  status=%s\n  output=%s\n' "$1" "$STATUS" "$OUTPUT" >&2
}
check_status() { if [ "$STATUS" -eq "$2" ]; then pass; else fail "$1 (expected status $2)"; fi; }
check_equal() { if [ "$2" = "$3" ]; then pass; else fail "$1: [$2] != [$3]"; fi; }
check_contains() { case "$OUTPUT" in *"$2"*) pass ;; *) fail "$1" ;; esac; }
check_lacks() { case "$OUTPUT" in *"$2"*) fail "$1" ;; *) pass ;; esac; }
check_present() { if [ -e "$2" ] || [ -L "$2" ]; then pass; else fail "$1"; fi; }
check_absent() { if [ ! -e "$2" ] && [ ! -L "$2" ]; then pass; else fail "$1"; fi; }
check_private() {
    check_lacks "$1 hides the private root" "$TEST_ROOT"
    check_lacks "$1 prints no file content" 'secret.marker'
    check_lacks "$1 prints no outside content" 'outside marker'
    check_equal "$1 invokes no external helper" "$(cat "$PROBE_LOG")" ''
    check_equal "$1 leaves no temporary file" "$(find "$TMPDIR" -mindepth 1 -print)" ''
}
# Names, modes, link targets, and checksums; a name may hold a newline.
snapshot() {
    [ -d "$CONFIG" ] || { printf 'absent\n'; return; }
    (
        CDPATH= cd -- "$CONFIG" || exit 1
        if stat -f '%Lp' . >/dev/null 2>&1; then
            find . -exec stat -f '%N %Lp' {} + | LC_ALL=C sort
        else
            find . -exec stat -c '%n %a' {} + | LC_ALL=C sort
        fi
        find . -type l -print -exec readlink {} \; | LC_ALL=C sort
        find . -type f -exec cksum {} \; | LC_ALL=C sort
    )
}
run_cli() {
    "$CLI" "$@" < /dev/null > "${TEST_ROOT}/stdout" 2> "${TEST_ROOT}/stderr"
    STATUS=$?
    STDOUT=$(cat "${TEST_ROOT}/stdout")
    STDERR=$(cat "${TEST_ROOT}/stderr")
    OUTPUT=$STDOUT
    [ -z "$STDERR" ] || OUTPUT="${OUTPUT}${OUTPUT:+$'\n'}${STDERR}"
}
run_tty() {
    local answer=$1
    shift
    OUTPUT=$("$PYTHON_BIN" "$PTY_CONFIRM" "$answer" "$CLI" "$@" 2>&1)
    STATUS=$?
}
reset_store() {
    rm -rf -- "$CONFIG"
    mkdir -p "$REPLACED"
    chmod 700 "$CONFIG" "${CONFIG}/dotfiles" "$REPLACED"
}
make_run() {
    local run="${REPLACED}/$1"
    mkdir "$run" "${run}/.config"
    printf 'zsh %s secret.marker\n' "$1" > "${run}/.zshrc"
    printf 'x\n' > "${run}/.config/starship.toml"
    chmod 700 "$run" "${run}/.config"
    chmod 600 "${run}/.zshrc" "${run}/.config/starship.toml"
}
make_four_runs() {
    reset_store
    make_run "$R1"
    make_run "$R2"
    printf 'seven\n' > "${REPLACED}/${R2}/.vimrc"
    chmod 600 "${REPLACED}/${R2}/.vimrc"
    make_run "$R3"
    make_run "$R4"
}

# --- syntax is refused before any state is read ------------------------------

run_cli help
check_contains 'help lists backup list' '  dotfiles backup list'
check_contains 'help lists backup prune' '  dotfiles backup prune --keep <n> [--yes]'

make_four_runs
chmod 755 "$REPLACED"
before=$(snapshot)
for arguments in 'backup' 'backup remove' 'backup list extra' 'backup list --yes' \
    'backup prune' 'backup prune --yes' 'backup prune --keep' 'backup prune --keep -1' \
    'backup prune --keep abc' 'backup prune --keep 01' 'backup prune --keep 1x' \
    'backup prune --keep +1' 'backup prune --keep 1234567890' 'backup prune --keep 1 --keep 2' \
    'backup prune --keep 1 --yes --yes' 'backup prune --keep 1 --force' 'backup prune --keep=1' \
    'backup prune --keep --yes'; do
    # shellcheck disable=SC2086 # Each case is a fixed list of blank-free words.
    run_cli $arguments
    check_status "${arguments} is invalid syntax" 2
    check_contains "${arguments} suggests help" "$SYNTAX"
    check_equal "${arguments} prints nothing to stdout" "$STDOUT" ''
done
run_cli backup prune --keep ''
check_status 'an empty retention count is invalid syntax' 2
check_equal 'invalid syntax reads and changes no state' "$(snapshot)" "$before"
check_private 'invalid syntax'

# --- with no copies, both commands succeed and create nothing ---------------

rm -rf -- "$CONFIG"
for subcommand in list 'prune --keep 0 --yes'; do
    # shellcheck disable=SC2086
    run_cli backup $subcommand
    check_status "backup ${subcommand} without a root succeeds" 0
    check_equal "backup ${subcommand} without a root reports no copies" "$OUTPUT" 'No preserved copies.'
    check_absent "backup ${subcommand} creates no root" "$CONFIG"
done
mkdir "$CONFIG"
for subcommand in list 'prune --keep 0 --yes'; do
    # shellcheck disable=SC2086
    run_cli backup $subcommand
    check_equal "backup ${subcommand} without dotfiles reports no copies" "$OUTPUT" 'No preserved copies.'
    check_absent "backup ${subcommand} creates no dotfiles directory" "${CONFIG}/dotfiles"
done
mkdir -m 700 "${CONFIG}/dotfiles"
for subcommand in list 'prune --keep 0 --yes'; do
    # shellcheck disable=SC2086
    run_cli backup $subcommand
    check_equal "backup ${subcommand} without replaced reports no copies" "$OUTPUT" 'No preserved copies.'
    check_absent "backup ${subcommand} creates no replaced directory" "$REPLACED"
done
reset_store
before=$(snapshot)
for subcommand in list 'prune --keep 0 --yes' 'prune --keep 3'; do
    # shellcheck disable=SC2086
    run_cli backup $subcommand
    check_status "backup ${subcommand} with an empty directory succeeds" 0
    check_equal "backup ${subcommand} with an empty directory reports no copies" "$OUTPUT" 'No preserved copies.'
done
check_equal 'an empty directory is unchanged' "$(snapshot)" "$before"
check_private 'empty storage'

# --- list is exact and read-only ---------------------------------------------

make_four_runs
before=$(snapshot)
run_cli backup list
check_status 'list succeeds' 0
check_equal 'list output is exact and newest first' "$STDOUT" \
    "Preserved copies in \$XDG_CONFIG_HOME/dotfiles/replaced, newest first:
${LINE4}
${LINE3}
${LINE2}
${LINE1}"
check_equal 'list writes no error' "$STDERR" ''
check_equal 'list changes nothing' "$(snapshot)" "$before"
check_private 'list'
mkdir -p "${HOME}/.config/dotfiles/replaced"
chmod 700 "${HOME}/.config/dotfiles" "${HOME}/.config/dotfiles/replaced"
REPLACED="${HOME}/.config/dotfiles/replaced" make_run "$R1"
OUTPUT=$(env -u XDG_CONFIG_HOME "$CLI" backup list 2>&1)
STATUS=$?
check_equal 'list below HOME uses the abbreviated root' "$OUTPUT" \
    "Preserved copies in \$HOME/.config/dotfiles/replaced, newest first:
${LINE1}"
rm -rf -- "${HOME}/.config"

# A run made by apply's own preservation code is listed, even when empty.
apply_run=$(
    # shellcheck source=../bin/dotfiles
    source "$CLI" && source "${PROJECT_ROOT}/lib/preserve.sh" &&
        dotfiles_preserve_prepare_run && printf '%s\n' "${DOTFILES_PRESERVE_RUN##*/}"
)
run_cli backup list
check_contains 'a run made by apply is a valid run' "  ${apply_run}  "
check_contains 'an empty run lists no files or bytes' '  0 files, 0 bytes'
rm -rf -- "${REPLACED:?}/${apply_run:?}"

# --- confirmation is required and exact ---------------------------------------

make_four_runs
before=$(snapshot)
run_cli backup prune --keep 2
check_status 'non-interactive prune without --yes is refused' 2
check_equal 'non-interactive refusal is exact' "$STDERR" \
    'error: non-interactive backup prune requires --yes; nothing was deleted'
check_equal 'non-interactive refusal deletes nothing' "$(snapshot)" "$before"
for answer in no y YES 'yes please' '' EOF; do
    run_tty "$answer" backup prune --keep 2
    check_status "answer [${answer}] cancels" 0
    check_contains "answer [${answer}] shows the prompt" 'Delete these runs? Type yes to continue:'
    check_contains "answer [${answer}] reports cancellation" 'Cancelled. Nothing was deleted.'
    check_equal "answer [${answer}] deletes nothing" "$(snapshot)" "$before"
done
run_tty yes backup prune --keep 2
check_status 'answering yes prunes' 0
check_contains 'answering yes deletes exactly the listed runs' "Deleted: ${R1}
Deleted: ${R2}
Pruned: 2 runs deleted, 2 kept."
check_absent 'the oldest run is deleted' "${REPLACED}/${R1}"
check_absent 'the second oldest run is deleted' "${REPLACED}/${R2}"
check_present 'a kept run remains' "${REPLACED}/${R3}"
check_present 'the newest run remains' "${REPLACED}/${R4}"
check_private 'confirmed prune'

# --- retention keeps the newest runs ------------------------------------------

make_four_runs
run_cli backup prune --keep 2 --yes
check_status 'prune --keep 2 --yes succeeds' 0
check_equal 'prune output is exact' "$STDOUT" \
    "Prune \$XDG_CONFIG_HOME/dotfiles/replaced: keep the newest 2 of 4 runs.
Runs to delete, oldest first:
${LINE1}
${LINE2}
Deleted: ${R1}
Deleted: ${R2}
Pruned: 2 runs deleted, 2 kept."
check_equal 'prune writes no error' "$STDERR" ''
check_equal 'only the two newest runs remain' "$(ls -A "$REPLACED")" "${R3}
${R4}"
kept_sum=$(cksum < "${REPLACED}/${R4}/.zshrc")
check_equal 'kept copies are unchanged' "$kept_sum" \
    "$(printf 'zsh %s secret.marker\n' "$R4" | cksum)"
make_four_runs
before=$(snapshot)
for keep in 4 9 999999999; do
    run_cli backup prune --keep "$keep"
    check_status "prune --keep ${keep} succeeds without confirmation" 0
    check_equal "prune --keep ${keep} has nothing to delete" "$OUTPUT" \
        "Nothing to delete: 4 runs, keeping the newest ${keep}."
done
check_equal 'a retention count at or above the run count deletes nothing' "$(snapshot)" "$before"
run_cli backup prune --keep 0 --yes
check_status 'prune --keep 0 --yes succeeds' 0
check_contains 'prune --keep 0 reports every run' 'Pruned: 4 runs deleted, 0 kept.'
check_equal 'prune --keep 0 deletes every valid run' "$(ls -A "$REPLACED")" ''
check_present 'prune never deletes the replaced directory' "$REPLACED"
reset_store
make_run 20260105T050505Z.BBBBBB
make_run 20260105T050505Z.aaaaaa
run_cli backup prune --keep 1 --yes
check_equal 'runs in one second are ordered by name' "$(ls -A "$REPLACED")" '20260105T050505Z.aaaaaa'

# --- the deletion boundary ----------------------------------------------------

reset_store
make_run "$R1"
make_run "$R2"
ln -s "$OUTSIDE" "${REPLACED}/20260105T050505Z.linkdd"
printf 'file\n' > "${REPLACED}/20260106T060606Z.fileee"
chmod 600 "${REPLACED}/20260106T060606Z.fileee"
mkfifo "${REPLACED}/20260107T070707Z.fifooo"
make_run old-run
make_run 20260108T080808Z.mode55
chmod 755 "${REPLACED}/20260108T080808Z.mode55"
make_run 20260109T090909Z.linkin
ln -s "${OUTSIDE}/marker" "${REPLACED}/20260109T090909Z.linkin/.vimrc"
make_run 20260110T101010Z.mode64
chmod 644 "${REPLACED}/20260110T101010Z.mode64/.zshrc"
make_run 20260111T111111Z.dir755
chmod 755 "${REPLACED}/20260111T111111Z.dir755/.config"
make_run 20260112T121212Z.toolong7
make_run "$(printf '20260113T131313Z.aaaaaa\nX')"
unexpected_before=$(snapshot | grep -v -e "$R1" -e "$R2")
run_cli backup list
check_equal 'list shows only valid runs and counts the rest' "$STDOUT" \
    "Preserved copies in \$XDG_CONFIG_HOME/dotfiles/replaced, newest first:
  ${R2}  2026-01-02 02:02:02 UTC  2 files, 44 bytes
${LINE1}
Unexpected entries not touched: 10"
run_cli backup prune --keep 0 --yes
check_status 'prune with unexpected entries succeeds' 0
check_contains 'prune reports the unexpected entries' 'Unexpected entries not touched: 10'
check_contains 'prune deletes only the valid runs' 'Pruned: 2 runs deleted, 0 kept.'
check_lacks 'prune never names an unexpected entry' 'linkdd'
check_equal 'every unexpected entry survives unchanged' "$(snapshot)" "$unexpected_before"
check_equal 'the linked outside directory is untouched' "$(cat "${OUTSIDE}/marker")" 'outside marker'
check_private 'unexpected entries'

for unsafe in link-replaced mode-replaced mode-dotfiles link-root; do
    rm -rf -- "$CONFIG" "${TEST_ROOT}/real-config"
    case "$unsafe" in
        link-replaced)
            mkdir -p "${TEST_ROOT}/real-config" "${CONFIG}/dotfiles"
            chmod 700 "${TEST_ROOT}/real-config" "${CONFIG}/dotfiles"
            ln -s "${TEST_ROOT}/real-config" "$REPLACED"
            REPLACED="${TEST_ROOT}/real-config" make_run "$R1"
            ;;
        mode-replaced) reset_store; make_run "$R1"; chmod 755 "$REPLACED" ;;
        mode-dotfiles) reset_store; make_run "$R1"; chmod 755 "${CONFIG}/dotfiles" ;;
        link-root)
            mkdir -p "${TEST_ROOT}/real-config/dotfiles/replaced"
            chmod 700 "${TEST_ROOT}/real-config/dotfiles" "${TEST_ROOT}/real-config/dotfiles/replaced"
            ln -s "${TEST_ROOT}/real-config" "$CONFIG"
            REPLACED="${TEST_ROOT}/real-config/dotfiles/replaced" make_run "$R1"
            ;;
    esac
    for subcommand in list 'prune --keep 0 --yes'; do
        # shellcheck disable=SC2086
        run_cli backup $subcommand
        check_status "backup ${subcommand} refuses ${unsafe}" 3
        check_equal "backup ${subcommand} ${unsafe} error is exact" "$STDERR" \
            'error: unsafe storage for replaced-file copies under $XDG_CONFIG_HOME/dotfiles
Use real directories that you own, with dotfiles and replaced at mode 0700. Nothing was deleted.'
        check_equal "backup ${subcommand} ${unsafe} prints nothing to stdout" "$STDOUT" ''
    done
    if [ "$unsafe" = link-replaced ]; then
        check_present 'a linked replaced directory is never followed' "${TEST_ROOT}/real-config/${R1}"
    elif [ "$unsafe" = link-root ]; then
        check_present 'a linked root is never followed' "${TEST_ROOT}/real-config/dotfiles/replaced/${R1}"
    else
        check_present "${unsafe} deletes nothing" "${REPLACED}/${R1}"
    fi
done
rm -rf -- "$CONFIG" "${TEST_ROOT}/real-config"

# --- a failure part-way reports what was deleted and what remains ------------

make_four_runs
OUTPUT=$(PATH="${RM_BIN}:${PATH}" DOTFILES_RM_PROBE_NAME="$R2" DOTFILES_RM_PROBE_MODE=partial \
    "$CLI" backup prune --keep 0 --yes 2> "${TEST_ROOT}/stderr" < /dev/null)
STATUS=$?
check_status 'a failed removal exits 4' 4
check_equal 'a failed removal reports each run' "${OUTPUT#*${LINE4}$'\n'}" "Deleted: ${R1}
Partly deleted: ${R2}
Not deleted: ${R3}
Not deleted: ${R4}"
check_equal 'a failed removal error is exact' "$(cat "${TEST_ROOT}/stderr")" \
    "error: run ${R2} could not be fully deleted; later runs were not attempted"
check_absent 'the run before the failure is deleted' "${REPLACED}/${R1}"
check_present 'the partly deleted run remains' "${REPLACED}/${R2}/.config/starship.toml"
check_present 'a later run remains' "${REPLACED}/${R3}/.zshrc"
check_present 'the last run remains' "${REPLACED}/${R4}/.zshrc"

make_four_runs
OUTPUT=$(PATH="${RM_BIN}:${PATH}" DOTFILES_RM_PROBE_NAME="$R1" DOTFILES_RM_PROBE_MODE=unsafe-next \
    DOTFILES_RM_PROBE_PATH="${REPLACED}/${R2}" "$CLI" backup prune --keep 0 --yes \
    2> "${TEST_ROOT}/stderr" < /dev/null)
STATUS=$?
check_status 'a run that becomes unsafe exits 3' 3
check_equal 'an unsafe run stops deletion' "${OUTPUT#*${LINE4}$'\n'}" "Deleted: ${R1}
Not deleted: ${R2}
Not deleted: ${R3}
Not deleted: ${R4}"
check_equal 'an unsafe run error is exact' "$(cat "${TEST_ROOT}/stderr")" \
    "error: run ${R2} changed or became unsafe before deletion; it was not deleted"
check_present 'the run that became unsafe is kept' "${REPLACED}/${R2}/.zshrc"

make_four_runs
OUTPUT=$(PATH="${RM_BIN}:${PATH}" DOTFILES_RM_PROBE_NAME="$R2" DOTFILES_RM_PROBE_MODE=term \
    "$CLI" backup prune --keep 0 --yes 2> "${TEST_ROOT}/stderr" < /dev/null)
STATUS=$?
check_status 'TERM during deletion exits 143' 143
check_equal 'TERM during deletion reports each run' "${OUTPUT#*${LINE4}$'\n'}" "Deleted: ${R1}
Deleted: ${R2}
Not deleted: ${R3}
Not deleted: ${R4}"
check_equal 'TERM error is exact' "$(cat "${TEST_ROOT}/stderr")" 'error: backup prune was interrupted'
check_present 'TERM leaves later runs' "${REPLACED}/${R3}/.zshrc"

# A signal during the check before the first removal, also where that check
# discards its own output or errors.
for step in 'storage_status 1' 'run_stats 1' 'storage_status 2'; do
    make_four_runs
    OUTPUT=$(bash -uc '
        . "$1/lib/backup.sh"
        DOTFILES_CONFIG_ROOT_LABEL=root
        dotfiles_backup_require_tools() { :; }
        dotfiles_backup_load() {
            DOTFILES_BACKUP_DIRECTORY=$replaced
            DOTFILES_BACKUP_UNEXPECTED=0
            DOTFILES_BACKUP_RUNS=$runs
        }
        dotfiles_backup_run_is_valid() { :; }
        dotfiles_backup_run_stats() { :; }
        dotfiles_backup_storage_status() { :; }
        replaced=$2 runs="$5 2 44
$4 2 44"
        case $3 in
            "storage_status 1") dotfiles_backup_storage_status() { kill -TERM "$$"; } ;;
            "storage_status 2") dotfiles_backup_storage_status() { { kill -TERM "$$"; :; } 2>/dev/null; } ;;
            "run_stats 1") dotfiles_backup_run_stats() { kill -TERM "$$"; } ;;
        esac
        dotfiles_backup_prune 0 1
    ' bash "$PROJECT_ROOT" "$REPLACED" "$step" "$R1" "$R2" 2> "${TEST_ROOT}/stderr" < /dev/null)
    STATUS=$?
    check_status "TERM in ${step} exits 143" 143
    check_equal "TERM in ${step} reports each run" "$(printf '%s\n' "$OUTPUT" | grep deleted:)" "Not deleted: ${R1}
Not deleted: ${R2}"
    check_equal "TERM in ${step} says that nothing was deleted" "$(cat "${TEST_ROOT}/stderr")" \
        'error: backup prune was interrupted; nothing was deleted'
    check_present "TERM in ${step} deletes nothing" "${REPLACED}/${R1}/.zshrc"
done
check_private 'failed and interrupted prune'

if [ "$failures" -ne 0 ]; then
    printf '%s of %s backup checks failed\n' "$failures" "$checks" >&2
    exit 1
fi

printf '%s backup checks passed\n' "$checks"

#!/usr/bin/env bash

# Standalone tool modules with one static file each: exact target, missing tool,
# replaced user file, idempotency, and a load check with the real tool.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
TEST_PARENT=$(CDPATH= cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
TEST_ROOT=$(mktemp -d "${TEST_PARENT%/}/dotfiles-tool-module-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TEST_ROOT"' EXIT

CLI="${PROJECT_ROOT}/bin/dotfiles"
PROBE_BIN="${TEST_ROOT}/probe-bin"
PROBE_LOG="${TEST_ROOT}/probe.log"
REAL_CHEZMOI=$(command -v chezmoi) || exit 1
REAL_VIM=$(command -v vim || true)
REAL_STARSHIP=$(command -v starship || true)
SYSTEM_BIN="${TEST_ROOT}/system-bin"
mkdir -p "$PROBE_BIN" "$SYSTEM_BIN" "${TEST_ROOT}/tmp"
: > "$PROBE_LOG"
# A private tool path without Vim, so that a missing command can be tested on
# systems that ship it.
printf '%s\n' '#!/bin/sh' 'exit 97' > "$PROBE_BIN/zsh"
chmod +x "$PROBE_BIN/zsh"
for directory in /usr/bin /bin; do
    for tool in "$directory"/*; do
        case "${tool##*/}" in vi|vim|vimdiff|view|ex|rvim|rview) continue ;; esac
        [ -e "${SYSTEM_BIN}/${tool##*/}" ] || ln -s "$tool" "${SYSTEM_BIN}/${tool##*/}"
    done
done
printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$0" >> "$PROBE_LOG"' 'exit 97' > "$PROBE_BIN/vim"
chmod +x "$PROBE_BIN/vim"
export PROBE_LOG
export DOTFILES_CHEZMOI_BIN=$REAL_CHEZMOI
export PATH="${PROBE_BIN}:${SYSTEM_BIN}"
export TMPDIR="${TEST_ROOT}/tmp"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS DOTFILES_SHARE_ROOTS

checks=0
failures=0
STATUS=0
OUTPUT=
CASE_HOME=
pass() { checks=$((checks + 1)); }
fail() {
    checks=$((checks + 1))
    failures=$((failures + 1))
    printf 'FAIL: %s\n  status=%s output=%s\n' "$1" "$STATUS" "$OUTPUT" >&2
}
check_status() { if [ "$STATUS" -eq "$2" ]; then pass; else fail "$1 (expected $2)"; fi; }
check_equal() { if [ "$2" = "$3" ]; then pass; else fail "$1: [$2] != [$3]"; fi; }
check_contains() { case "$OUTPUT" in *"$2"*) pass ;; *) fail "$1" ;; esac; }
new_case() { CASE_HOME="${TEST_ROOT}/homes/$1"; mkdir -p "$CASE_HOME"; }
run_cli() {
    OUTPUT=$(HOME="$CASE_HOME" "$CLI" "$@" 2>&1)
    STATUS=$?
}
home_files() { (CDPATH= cd -- "$CASE_HOME" && find . -type f | LC_ALL=C sort | tr '\n' ' '); }

# check_module <module> <target> <source> <missing message>
check_module() {
    local module=$1 target=$2 source=$3 missing=$4
    new_case "${module}-fresh"
    prepare_home "$module"
    run_cli resolve --modules "$module" --platform macos
    check_equal "$module is standalone" "$OUTPUT" "$module"
    run_cli resolve --modules "$module" --platform debian
    check_status "$module rejects Debian" 3
    run_cli plan --modules "$module" --platform macos
    check_contains "$module plans its file" "create ${module} chezmoi:target:${target}"
    check_contains "$module plans one change" 'Plan: 1 configuration change for macos'
    run_cli apply --modules "$module" --platform macos --yes
    check_status "$module applies" 0
    check_equal "$module creates only its file" "$(home_files | sed "s# *\\./Applications/[^ ]*##")" "./${target} "
    if cmp -s "${PROJECT_ROOT}/${source}" "${CASE_HOME}/${target}"; then pass; else fail "$module file matches its source"; fi
    run_cli apply --modules "$module" --platform macos --yes
    check_equal "$module converges" "$OUTPUT" 'No changes.'
    printf 'user content\n' > "${CASE_HOME}/${target}"
    run_cli plan --modules "$module" --platform macos
    check_contains "$module plans to update a user file" "update ${module} chezmoi:target:${target}"
    if [ "$module" = terminal.ghostty ] && [ -e /Applications/Ghostty.app ]; then return 0; fi
    new_case "${module}-missing"
    hide_tool "$module"
    run_cli apply --modules "$module" --platform macos --yes
    show_tool "$module"
    check_status "$module without its tool stops before any change" 5
    check_contains "$module names the missing tool" "$missing"
    check_equal "$module without its tool creates nothing" "$(home_files)" ''
}
# Ghostty is an application: a placeholder in the user folder makes it present.
prepare_home() {
    [ "$1" = terminal.ghostty ] || return 0
    mkdir -p "${CASE_HOME}/Applications/Ghostty.app/Contents"
    : > "${CASE_HOME}/Applications/Ghostty.app/Contents/Info.plist"
}
hide_tool() { case "$1" in editor.vim) mv "$PROBE_BIN/vim" "$PROBE_BIN/vim.hidden" ;; esac; }
show_tool() { case "$1" in editor.vim) mv "$PROBE_BIN/vim.hidden" "$PROBE_BIN/vim" ;; esac; }

check_module editor.vim .vimrc home/dot_vimrc 'module editor.vim requires command vim on macos'
if [ -e /Applications/Ghostty.app ]; then
    printf 'note: Ghostty is installed; its missing-application check did not run\n'
fi
check_module terminal.ghostty .config/ghostty/config.ghostty home/dot_config/ghostty/config.ghostty \
    'module terminal.ghostty requires application Ghostty.app on macos'

# The generic application check (ADR 0019), with a name that no system has.
FIXTURE="${TEST_ROOT}/application-fixture"
mkdir -p "${FIXTURE}/.chezmoidata"
cp -R "${PROJECT_ROOT}/tests/fixtures/prerequisite-check/catalog/." "${FIXTURE}/.chezmoidata/"
check_application() { run_cli_from "$FIXTURE" prerequisite check --modules shell.application --platform "$1"; }
run_cli_from() { OUTPUT=$(HOME="$CASE_HOME" DOTFILES_SOURCE_DIR="$1" "$CLI" "${@:2}" 2>&1); STATUS=$?; }
new_case application-check
check_application macos
check_status 'a missing application is reported' 5
check_contains 'a missing application is named' 'missing: shell.application application example.app'
check_contains 'application folders are named without the home path' 'user=$HOME/Applications;system=/Applications;'
mkdir -p "${CASE_HOME}/Applications/example.app/Contents/Info.plist"
check_application macos
check_status 'a folder instead of Info.plist is not an application' 5
rmdir "${CASE_HOME}/Applications/example.app/Contents/Info.plist"
: > "${CASE_HOME}/Applications/example.app/Contents/Info.plist"
chmod 000 "${CASE_HOME}/Applications/example.app/Contents/Info.plist"
check_application macos
check_status 'an unreadable Info.plist still proves presence' 0
check_contains 'a present application is named' 'present: shell.application application example.app'
check_application debian
check_status 'Debian cannot check applications' 4
CASE_HOME="${CASE_HOME}/"
rm -rf "${CASE_HOME}Applications"
check_application macos
check_contains 'a trailing slash in HOME does not reveal the path' 'user=$HOME/Applications;system=/Applications;'
CASE_HOME=${CASE_HOME%/}
run_cli_from "$FIXTURE" plan --modules shell.application --platform debian
check_status 'a plan on Debian stops' 4
check_contains 'a plan repeats the reason of the checker' 'error: module shell.application application example.app cannot be checked on debian'

# An application in the system folder is found too. Any installed one will do.
system_application=
for directory in /Applications/*.app; do
    case "${directory##*/}" in *[!A-Za-z0-9._-]*) continue ;; esac
    [ -f "${directory}/Contents/Info.plist" ] || continue
    system_application=${directory##*/}
    break
done
application_manifest="${FIXTURE}/.chezmoidata/modules/shell/application.toml"
set_application() {
    awk -v value="$1" '/^prerequisites.macos.applications/ { print "prerequisites.macos.applications = [\"" value "\"]"; next } { print }' \
        "$application_manifest" > "${application_manifest}.new" && mv "${application_manifest}.new" "$application_manifest"
}
if [ -n "$system_application" ]; then
    set_application "$system_application"
    check_application macos
    check_status 'an application in the system folder is found' 0
else
    printf 'note: /Applications has no usable application; the system folder check did not run\n'
fi
set_application com.example.tool
run_cli_from "$FIXTURE" catalog validate
check_status 'a macOS identifier without .app is invalid catalog data' 3
check_contains 'the invalid identifier is named' 'module shell.application macos applications contains application identifier without .app com.example.tool'

# An application and an artifact together pass the recheck before comparison.
new_case application-and-artifact
prepare_home terminal.ghostty
mkdir -p "${CASE_HOME}/.local/share/zsh-autosuggestions"
: > "${CASE_HOME}/.local/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
run_cli apply --modules shell.zsh.autosuggestions,terminal.ghostty --platform macos --yes
check_status 'an application and an artifact apply together' 0
check_contains 'both modules are applied' 'Apply complete: 3 completed, 0 failed, 0 unattempted'
check_equal 'no tool ran' "$(cat "$PROBE_LOG")" ''

# A real Vim loads the file without an error. The maps need the fzf commands.
if [ -n "$REAL_VIM" ] && "$REAL_VIM" --version | grep -F '+eval' >/dev/null; then
    run_vim() {
        OUTPUT=$(HOME="$CASE_HOME" COLORTERM="$1" TERM=xterm "$REAL_VIM" -Nu "${PROJECT_ROOT}/home/dot_vimrc" \
            -i NONE -n -es --cmd "$2" -c 'doautocmd VimEnter' \
            -c 'call writefile([&number . &smartcase . &laststatus . &ttimeoutlen . &termguicolors, maparg(" f", "n"), v:errmsg], $HOME . "/state")' \
            -c 'qall!' 2>&1 < /dev/null)
        STATUS=$?
        OUTPUT=$(cat "$CASE_HOME/state" 2>/dev/null)
    }
    new_case vim-runtime
    run_vim '' ''
    check_equal 'Vim loads the defaults without fzf' "$OUTPUT" '1121000'
    run_vim truecolor 'command Files echo'
    check_equal 'Vim maps fzf and uses 24-bit colors' "$OUTPUT" $'1121001\n:Files<CR>'
else
    printf 'note: Vim with +eval is not installed; the load checks did not run\n'
fi

# A real Ghostty accepts the file. It writes over shared output, so it gets its own.
REAL_GHOSTTY=/Applications/Ghostty.app/Contents/MacOS/ghostty
if [ -x "$REAL_GHOSTTY" ]; then
    new_case ghostty-runtime
    mkdir -p "$CASE_HOME/.config/ghostty"
    cp "${PROJECT_ROOT}/home/dot_config/ghostty/config.ghostty" "$CASE_HOME/.config/ghostty/config.ghostty"
    env -i HOME="$CASE_HOME" PATH=/usr/bin:/bin "$REAL_GHOSTTY" +validate-config > "$CASE_HOME/messages" 2>&1
    STATUS=$?
    OUTPUT=$(cat "$CASE_HOME/messages")
    check_status 'Ghostty accepts the configuration' 0
    check_equal 'Ghostty reports no message' "$OUTPUT" ''
else
    printf 'note: Ghostty is not installed; its configuration was not validated\n'
fi

# A real Starship accepts every module name in the managed prompt configuration.
if [ -n "$REAL_STARSHIP" ]; then
    new_case starship-runtime
    OUTPUT=$(HOME="$CASE_HOME" STARSHIP_CACHE="$CASE_HOME/cache" STARSHIP_CONFIG="${PROJECT_ROOT}/home/dot_config/starship.toml" \
        "$REAL_STARSHIP" print-config 2>"$CASE_HOME/errors")
    STATUS=$?
    check_equal 'Starship reads the configuration without a message' "$(cat "$CASE_HOME/errors")" ''
    for name in package aws gcloud azure kubernetes openstack docker_context localip nats pulumi terraform netns container singularity; do
        check_equal "Starship disables ${name}" "$(printf '%s\n' "$OUTPUT" | awk -v want="[${name}]" '/^\[/ { on = ($0 == want) } on && /^disabled = / { print $3 }')" true
    done
    check_equal 'Starship keeps the folder module' "$(printf '%s\n' "$OUTPUT" | awk '/^\[/ { on = ($0 == "[directory]") } on && /^disabled = / { print $3 }')" false
else
    printf 'note: Starship is not installed; its configuration was not loaded\n'
fi

if [ "$failures" -ne 0 ]; then
    printf '%s of %s tool module checks failed\n' "$failures" "$checks" >&2
    exit 1
fi
printf '%s tool module checks passed\n' "$checks"

#!/usr/bin/env bash

# Optional Zsh integrations (ADRs 0017 and 0018): exact activations, their fixed
# order, selected targets, and unchanged bytes for existing compositions.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
TEST_PARENT=$(CDPATH= cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
TEST_ROOT=$(mktemp -d "${TEST_PARENT%/}/dotfiles-zsh-module-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TEST_ROOT"' EXIT

CLI="${PROJECT_ROOT}/bin/dotfiles"
PROBE_BIN="${TEST_ROOT}/probe-bin"
PROBE_LOG="${TEST_ROOT}/probe.log"
SHARE_ROOT="${TEST_ROOT}/share"
REAL_CHEZMOI=$(command -v chezmoi) || exit 1
REAL_ZSH=$(command -v zsh || true)
mkdir -p "$PROBE_BIN" "$SHARE_ROOT/zsh-autosuggestions" "$SHARE_ROOT/zsh-syntax-highlighting" "${TEST_ROOT}/tmp"
: > "$PROBE_LOG"
: > "$SHARE_ROOT/zsh-autosuggestions/zsh-autosuggestions.zsh"
HIGHLIGHT_DIRECTORY="$SHARE_ROOT/zsh-syntax-highlighting"
: > "$HIGHLIGHT_DIRECTORY/zsh-syntax-highlighting.zsh"
for probe in zsh starship fzf zoxide vim brew mise apt apt-get sudo curl git; do
    printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$0" >> "$PROBE_LOG"' 'exit 97' > "$PROBE_BIN/$probe"
    chmod +x "$PROBE_BIN/$probe"
done
export PROBE_LOG
export DOTFILES_CHEZMOI_BIN=$REAL_CHEZMOI
export DOTFILES_SHARE_ROOTS=$SHARE_ROOT
export PATH="${PROBE_BIN}:/usr/bin:/bin"
export TMPDIR="${TEST_ROOT}/tmp"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS XDG_CACHE_HOME FPATH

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
check_lacks() { case "$OUTPUT" in *"$2"*) fail "$1" ;; *) pass ;; esac; }

run_cli() {
    OUTPUT=$(HOME="$CASE_HOME" "$CLI" "$@" 2>&1)
    STATUS=$?
}
# Applies one selection to a new HOME. The trailing byte keeps final newlines.
apply_new() {
    local name=$1
    shift
    CASE_HOME="${TEST_ROOT}/homes/${name}"
    mkdir -p "$CASE_HOME"
    run_cli apply "$@" --platform macos --yes
    check_status "$name applies" 0
    ZSHRC=$(cat "$CASE_HOME/.zshrc" 2>/dev/null; printf x)
}
mode_of() {
    if stat -f '%Lp' "$1" >/dev/null 2>&1; then stat -f '%Lp' "$1"; else stat -c '%a' "$1"; fi
}
# Starts the real Zsh without system startup files and reads the managed file.
run_zsh() {
    OUTPUT=$(HOME="$CASE_HOME" "$REAL_ZSH" -fc "source \"\$HOME/.zshrc\"; $1" 2>&1 < /dev/null)
    STATUS=$?
}
home_files() { (CDPATH= cd -- "$CASE_HOME" && find . -type f | LC_ALL=C sort | tr '\n' ' '); }

HEADER='# Managed by dotfiles. Keep core startup deliberately minimal.'
SUGGEST_CONFIG='source -- "$HOME/.config/zsh/autosuggestions.zsh"'
SUGGEST_ARTIFACT="source -- '${SHARE_ROOT}/zsh-autosuggestions/zsh-autosuggestions.zsh'"
HIGHLIGHT_ARTIFACT="source -- '${HIGHLIGHT_DIRECTORY}/zsh-syntax-highlighting.zsh'"
STARSHIP='eval "$(starship init zsh)"'
LOCAL_LINES='if [[ -f "$HOME/.config/zsh/local.zsh" && -r "$HOME/.config/zsh/local.zsh" ]]; then
  source -- "$HOME/.config/zsh/local.zsh"
fi'

# Existing compositions keep their exact bytes.
apply_new core --modules shell.zsh
CORE_ZSHRC=$ZSHRC
check_equal 'core bytes' "$ZSHRC" "$(printf '%s\nx' "$HEADER")"
apply_new personal --profile personal.workstation
check_equal 'personal workstation bytes' "$ZSHRC" "$(printf '%s\n%s\n%s\n\nx' "$HEADER" "$SUGGEST_CONFIG" "$SUGGEST_ARTIFACT")"
PERSONAL_ZSHRC=$ZSHRC
apply_new personal-git --profile personal.workstation --add vcs.git
check_equal 'personal workstation with Git bytes' "$ZSHRC" "$PERSONAL_ZSHRC"
apply_new minimal --profile shell.minimal
check_equal 'minimal shell bytes' "$ZSHRC" "$(printf '%s\n%s\n%s\n\n%s\nx' "$HEADER" "$SUGGEST_CONFIG" "$SUGGEST_ARTIFACT" "$STARSHIP")"

# shell.zsh.local adds one activation and no target.
CASE_HOME="${TEST_ROOT}/homes/unused"
mkdir -p "$CASE_HOME"
run_cli resolve --modules shell.zsh.local --platform macos
check_equal 'local include resolves its dependency' "$OUTPUT" "$(printf 'shell.zsh\nshell.zsh.local')"
run_cli resolve --modules shell.zsh.local --platform debian
check_status 'local include rejects Debian' 3
check_contains 'local include names the unsupported platform' 'module shell.zsh.local does not support platform debian'
for profile in shell.minimal personal.workstation development.workstation; do
    run_cli resolve --profile "$profile" --platform macos
    check_lacks "$profile does not request the local include" shell.zsh.local
done
run_cli plan --modules shell.zsh.local --platform macos
check_contains 'local include plans one change' 'Plan: 1 configuration change for macos'
check_contains 'local include plans .zshrc' 'create shell.zsh chezmoi:target:.zshrc'
check_lacks 'local include plan hides the user file' local.zsh

apply_new local --modules shell.zsh.local
check_equal 'local include bytes' "${ZSHRC%x}" "${CORE_ZSHRC%x}${LOCAL_LINES}"$'\n'
check_equal 'local include creates only .zshrc' "$(home_files)" './.zshrc '
run_cli apply --modules shell.zsh.local --platform macos --yes
check_equal 'local include converges' "$OUTPUT" 'No changes.'
mkdir -p "$CASE_HOME/.config/zsh"
printf 'private sentinel\n' > "$CASE_HOME/.config/zsh/local.zsh"
run_cli apply --modules shell.zsh --platform macos --yes
check_status 'deselecting the local include applies' 0
check_equal 'deselecting removes the activation' "$(cat "$CASE_HOME/.zshrc"; printf x)" "$CORE_ZSHRC"
check_equal 'deselecting keeps the user file' "$(cat "$CASE_HOME/.config/zsh/local.zsh")" 'private sentinel'
check_lacks 'apply output hides the user file' sentinel

# Modules with one managed file each: the file, its activation, and nothing else.
for name in history completion aliases; do
    module="shell.zsh.${name}"
    target=".config/zsh/${name}.zsh"
    activation="source -- \"\$HOME/${target}\""
    CASE_HOME="${TEST_ROOT}/homes/plan-${name}"
    mkdir -p "$CASE_HOME"
    run_cli resolve --modules "$module" --platform macos
    check_equal "$module resolves its dependency" "$OUTPUT" "$(printf 'shell.zsh\n%s' "$module")"
    run_cli resolve --modules "$module" --platform debian
    check_status "$module rejects Debian" 3
    run_cli plan --modules "$module" --platform macos
    check_contains "$module plans its file" "create ${module} chezmoi:target:${target}"
    check_contains "$module plans two changes" 'Plan: 2 configuration changes for macos'
    apply_new "$name" --modules "$module"
    check_equal "$module bytes" "${ZSHRC%x}" "${CORE_ZSHRC%x}${activation}"$'\n'
    check_equal "$module creates its file and .zshrc" "$(home_files)" "./${target} ./.zshrc "
    check_equal "$module file matches its source" "$(cat "$CASE_HOME/$target")" "$(cat "${PROJECT_ROOT}/home/dot_config/zsh/${name}.zsh")"
    run_cli apply --modules "$module" --platform macos --yes
    check_equal "$module converges" "$OUTPUT" 'No changes.'
done

# runtime.mise is standalone: alone it never touches .zshrc.
apply_new mise --modules runtime.mise
check_equal 'mise alone creates only its file' "$(home_files)" './.config/mise/conf.d/dotfiles.toml '
check_equal 'mise file matches its source' "$(cat "$CASE_HOME/.config/mise/conf.d/dotfiles.toml")" "$(cat "${PROJECT_ROOT}/home/dot_config/mise/conf.d/dotfiles.toml")"
run_cli apply --modules runtime.mise --platform macos --yes
check_equal 'mise converges' "$OUTPUT" 'No changes.'
mkdir -p "$CASE_HOME/.config/mise"
printf 'user sentinel\n' > "$CASE_HOME/.config/mise/config.toml"
run_cli apply --modules runtime.mise,shell.zsh --platform macos --yes
check_status 'mise with Zsh applies' 0
check_equal 'mise with Zsh bytes' "$(cat "$CASE_HOME/.zshrc"; printf x)" "${CORE_ZSHRC%x}eval \"\$(mise activate zsh)\""$'\n'x
check_equal 'the user mise configuration is untouched' "$(cat "$CASE_HOME/.config/mise/config.toml")" 'user sentinel'
run_cli resolve --modules runtime.mise --platform debian
check_status 'mise rejects Debian' 3
mv "$PROBE_BIN/mise" "$PROBE_BIN/mise.hidden"
CASE_HOME="${TEST_ROOT}/homes/mise-missing"
mkdir -p "$CASE_HOME"
run_cli apply --modules runtime.mise --platform macos --yes
check_status 'missing mise stops before any change' 5
check_contains 'missing mise is named' 'module runtime.mise requires command mise on macos'
check_equal 'missing mise creates nothing' "$(home_files)" ''
mv "$PROBE_BIN/mise.hidden" "$PROBE_BIN/mise"

# Modules with only an activation: one line, no target, and a named prerequisite.
for name in fzf zoxide; do
    module="cli.${name}"
    case "$name" in
        fzf) activation='source <(fzf --zsh)' ;;
        zoxide) activation='eval "$(zoxide init zsh)"' ;;
    esac
    CASE_HOME="${TEST_ROOT}/homes/plan-${name}"
    mkdir -p "$CASE_HOME"
    run_cli resolve --modules "$module" --platform macos
    check_equal "$module resolves its dependency" "$OUTPUT" "$(printf 'shell.zsh\n%s' "$module")"
    run_cli resolve --modules "$module" --platform debian
    check_status "$module rejects Debian" 3
    run_cli plan --modules "$module" --platform macos
    check_contains "$module plans one change" 'Plan: 1 configuration change for macos'
    check_contains "$module plans .zshrc" 'create shell.zsh chezmoi:target:.zshrc'
    apply_new "$name" --modules "$module"
    check_equal "$module bytes" "${ZSHRC%x}" "${CORE_ZSHRC%x}${activation}"$'\n'
    check_equal "$module creates only .zshrc" "$(home_files)" './.zshrc '
    run_cli apply --modules "$module" --platform macos --yes
    check_equal "$module converges" "$OUTPUT" 'No changes.'
    mv "$PROBE_BIN/$name" "$PROBE_BIN/${name}.hidden"
    CASE_HOME="${TEST_ROOT}/homes/missing-${name}"
    mkdir -p "$CASE_HOME"
    run_cli apply --modules "$module" --platform macos --yes
    check_status "missing $name stops before any change" 5
    check_contains "missing $name is named" "module ${module} requires command ${name} on macos"
    check_equal "missing $name creates nothing" "$(home_files)" ''
    mv "$PROBE_BIN/${name}.hidden" "$PROBE_BIN/$name"
done

# shell.zsh.syntax-highlighting sources one verified artifact as the last line.
HIGHLIGHT=shell.zsh.syntax-highlighting
CASE_HOME="${TEST_ROOT}/homes/unused"
run_cli resolve --modules "$HIGHLIGHT" --platform macos
check_equal 'highlighting resolves its dependency' "$OUTPUT" "$(printf 'shell.zsh\n%s' "$HIGHLIGHT")"
run_cli resolve --modules "$HIGHLIGHT" --platform debian
check_status 'highlighting rejects Debian' 3
apply_new highlight --modules "$HIGHLIGHT"
check_equal 'highlighting bytes' "${ZSHRC%x}" "${CORE_ZSHRC%x}${HIGHLIGHT_ARTIFACT}"$'\n'
check_equal 'highlighting creates only .zshrc' "$(home_files)" './.zshrc '
run_cli apply --modules "$HIGHLIGHT" --platform macos --yes
check_equal 'highlighting converges' "$OUTPUT" 'No changes.'
apply_new both-artifacts --modules "shell.zsh.autosuggestions,${HIGHLIGHT}"
check_equal 'both artifacts render in order' "$(grep -F "$SHARE_ROOT" "$CASE_HOME/.zshrc")" "$(printf '%s\n%s' "$SUGGEST_ARTIFACT" "$HIGHLIGHT_ARTIFACT")"

# A quote in the share root stays inside one Zsh string.
QUOTED_ROOT="${TEST_ROOT}/it's shared"
cp -R "$SHARE_ROOT" "$QUOTED_ROOT"
DOTFILES_SHARE_ROOTS=$QUOTED_ROOT apply_new quoted-artifact --modules "$HIGHLIGHT"
check_equal 'highlighting path is quoted' "$(tail -n 1 "$CASE_HOME/.zshrc")" "source -- '${TEST_ROOT}/it'\\''s shared/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh'"

# A missing plugin, and a link that moves before comparison or during apply.
mv "$HIGHLIGHT_DIRECTORY" "${HIGHLIGHT_DIRECTORY}.hidden"
CASE_HOME="${TEST_ROOT}/homes/highlight-missing"
mkdir -p "$CASE_HOME"
run_cli apply --modules "$HIGHLIGHT" --platform macos --yes
check_status 'missing highlighting plugin stops before any change' 5
check_contains 'missing highlighting plugin is named' "module ${HIGHLIGHT} requires artifact share:zsh-syntax-highlighting/zsh-syntax-highlighting.zsh on macos"
check_equal 'missing highlighting plugin creates nothing' "$(home_files)" ''
mkdir "$HIGHLIGHT_DIRECTORY"
: > "$HIGHLIGHT_DIRECTORY/first.zsh"
: > "$HIGHLIGHT_DIRECTORY/second.zsh"
HIGHLIGHT_LINK="$HIGHLIGHT_DIRECTORY/zsh-syntax-highlighting.zsh"
MOVING_CHEZMOI="${TEST_ROOT}/moving-chezmoi"
printf '%s\n' '#!/bin/sh' '"$DOTFILES_CHEZMOI_BIN" "$@"' 'status=$?' \
    'ln -sf second.zsh "$MOVING_LINK"' 'exit "$status"' > "$MOVING_CHEZMOI"
chmod +x "$MOVING_CHEZMOI"
export MOVING_LINK=$HIGHLIGHT_LINK

ln -s first.zsh "$HIGHLIGHT_LINK"
CASE_HOME="${TEST_ROOT}/homes/highlight-moves-early"
mkdir -p "$CASE_HOME"
DOTFILES_RENDER_CHEZMOI_BIN=$MOVING_CHEZMOI run_cli plan --modules "$HIGHLIGHT" --platform macos
check_status 'a plugin that moves before comparison stops the plan' 3
check_lacks 'a plugin that moves before comparison prints no plan' 'Plan:'

# With both plugins selected, a change of either one is noticed.
SUGGEST_DIRECTORY="$SHARE_ROOT/zsh-autosuggestions"
mv "$SUGGEST_DIRECTORY" "${SUGGEST_DIRECTORY}.hidden"
mkdir "$SUGGEST_DIRECTORY"
: > "$SUGGEST_DIRECTORY/first.zsh"
: > "$SUGGEST_DIRECTORY/second.zsh"
for MOVING_LINK in "$HIGHLIGHT_LINK" "$SUGGEST_DIRECTORY/zsh-autosuggestions.zsh"; do
    moving=$(basename -- "$MOVING_LINK" .zsh)
    ln -sf first.zsh "$HIGHLIGHT_LINK"
    ln -sf first.zsh "$SUGGEST_DIRECTORY/zsh-autosuggestions.zsh"
    CASE_HOME="${TEST_ROOT}/homes/moves-late-${moving}"
    mkdir -p "$CASE_HOME"
    DOTFILES_APPLY_CHEZMOI_BIN=$MOVING_CHEZMOI run_cli apply --modules "shell.zsh.autosuggestions,${HIGHLIGHT}" --platform macos --yes
    check_status "${moving} that moves during apply stops before .zshrc" 6
    check_contains "${moving} that moves during apply keeps the first target" 'Apply failed: 1 completed, 1 failed, 0 unattempted'
    check_equal "${moving} that moves during apply never reaches .zshrc" "$(home_files)" './.config/zsh/autosuggestions.zsh '
done
rm -rf "$HIGHLIGHT_DIRECTORY" "$SUGGEST_DIRECTORY"
mv "${HIGHLIGHT_DIRECTORY}.hidden" "$HIGHLIGHT_DIRECTORY"
mv "${SUGGEST_DIRECTORY}.hidden" "$SUGGEST_DIRECTORY"

# Only the listed pairs of module and locator may enter the render context
# (ADR 0018), whatever a manifest declares.
CHANGED_SOURCE="${TEST_ROOT}/changed-source"
mkdir -p "$SHARE_ROOT/other"
: > "$SHARE_ROOT/other/plugin.zsh"
# expect_rejected_artifacts <name> <module> <manifest> <TOML array, or nothing>
expect_rejected_artifacts() {
    local name=$1 module=$2 manifest=$3 value=$4
    rm -rf "$CHANGED_SOURCE"
    mkdir "$CHANGED_SOURCE"
    cp -R "${PROJECT_ROOT}/.chezmoidata" "${PROJECT_ROOT}/home" "$CHANGED_SOURCE/"
    sed '/^prerequisites.macos.artifacts/d' "${PROJECT_ROOT}/.chezmoidata/modules/${manifest}" > "${CHANGED_SOURCE}/.chezmoidata/modules/${manifest}"
    [ -z "$value" ] || printf 'prerequisites.macos.artifacts = %s\n' "$value" >> "${CHANGED_SOURCE}/.chezmoidata/modules/${manifest}"
    CASE_HOME="${TEST_ROOT}/homes/rejected-${name// /-}"
    mkdir -p "$CASE_HOME"
    DOTFILES_SOURCE_DIR=$CHANGED_SOURCE run_cli catalog validate
    check_status "${name} is valid catalog data" 0
    DOTFILES_SOURCE_DIR=$CHANGED_SOURCE run_cli apply --modules "$module" --platform macos --yes
    check_status "${name} is rejected" 3
    check_equal "${name} changes nothing" "$(home_files)" ''
}
for pair in "autosuggestions shell/zsh/autosuggestions.toml" "syntax-highlighting shell/zsh/syntax-highlighting.toml"; do
    name=${pair%% *}
    manifest=${pair#* }
    expect_rejected_artifacts "another locator for ${name}" "shell.zsh.${name}" "$manifest" '["share:other/plugin.zsh"]'
    expect_rejected_artifacts "an extra locator for ${name}" "shell.zsh.${name}" "$manifest" "[\"share:zsh-${name}/zsh-${name}.zsh\", \"share:other/plugin.zsh\"]"
    expect_rejected_artifacts "no locator for ${name}" "shell.zsh.${name}" "$manifest" ''
done
expect_rejected_artifacts 'an artifact of another module' vcs.git vcs/git.toml '["share:other/plugin.zsh"]'

# ADR 0018 order for every released integration.
apply_new ordered --modules shell.zsh.syntax-highlighting,shell.zsh.local,prompt.starship,shell.zsh.autosuggestions,shell.zsh.aliases,shell.zsh.completion,shell.zsh.history,runtime.mise,cli.zoxide,cli.fzf
previous=0
while IFS= read -r activation; do
    count=$(grep -cFx -- "$activation" "$CASE_HOME/.zshrc")
    check_equal "appears once: $activation" "$count" 1
    line=$(grep -nFx -- "$activation" "$CASE_HOME/.zshrc" | head -n 1 | cut -d: -f1)
    if [ "${line:-0}" -gt "$previous" ]; then pass; else fail "out of order: $activation"; fi
    previous=${line:-0}
done <<ORDER
$HEADER
source -- "\$HOME/.config/zsh/history.zsh"
source -- "\$HOME/.config/zsh/completion.zsh"
source -- "\$HOME/.config/zsh/aliases.zsh"
$SUGGEST_CONFIG
$SUGGEST_ARTIFACT
eval "\$(mise activate zsh)"
source <(fzf --zsh)
eval "\$(zoxide init zsh)"
$STARSHIP
${LOCAL_LINES%%$'\n'*}
$HIGHLIGHT_ARTIFACT
ORDER
check_equal 'highlighting is the last line' "$(tail -n 1 "$CASE_HOME/.zshrc")" "$HIGHLIGHT_ARTIFACT"

# The development profile (ADR 0020): every requested module, and nothing else.
CASE_HOME="${TEST_ROOT}/homes/development"
mkdir -p "${CASE_HOME}/Applications/Ghostty.app/Contents"
: > "${CASE_HOME}/Applications/Ghostty.app/Contents/Info.plist"
run_cli apply --profile development.workstation --platform macos --yes
check_status 'development profile applies' 0
check_contains 'development profile plans ten targets' 'Plan: 10 configuration changes for macos'
check_equal 'development profile creates only its targets' "$(home_files)" "$(printf './%s ' \
    .config/ghostty/config.ghostty .config/git/dotfiles-baseline.inc .config/mise/conf.d/dotfiles.toml .config/starship.toml \
    .config/zsh/aliases.zsh .config/zsh/autosuggestions.zsh .config/zsh/completion.zsh .config/zsh/history.zsh .vimrc .zshrc \
    Applications/Ghostty.app/Contents/Info.plist)"
check_lacks 'development profile does not request the local include' shell.zsh.local
check_equal 'development profile activates everything except the local include' "$(grep -v '^$' "$CASE_HOME/.zshrc")" "$(printf '%s\n' "$HEADER" \
    'source -- "$HOME/.config/zsh/history.zsh"' 'source -- "$HOME/.config/zsh/completion.zsh"' 'source -- "$HOME/.config/zsh/aliases.zsh"' \
    "$SUGGEST_CONFIG" "$SUGGEST_ARTIFACT" 'eval "$(mise activate zsh)"' 'source <(fzf --zsh)' 'eval "$(zoxide init zsh)"' "$STARSHIP" "$HIGHLIGHT_ARTIFACT")"
run_cli apply --profile development.workstation --platform macos --yes
check_equal 'development profile converges' "$OUTPUT" 'No changes.'
mv "$PROBE_BIN/zoxide" "$PROBE_BIN/zoxide.hidden"
CASE_HOME="${TEST_ROOT}/homes/development-missing"
mkdir -p "${CASE_HOME}/Applications/Ghostty.app/Contents"
: > "${CASE_HOME}/Applications/Ghostty.app/Contents/Info.plist"
run_cli apply --profile development.workstation --platform macos --yes
check_status 'development profile without one tool stops' 5
check_contains 'development profile names the missing tool' 'module cli.zoxide requires command zoxide on macos'
check_equal 'development profile without one tool changes nothing' "$(home_files)" './Applications/Ghostty.app/Contents/Info.plist '
mv "$PROBE_BIN/zoxide.hidden" "$PROBE_BIN/zoxide"

check_equal 'no prerequisite, provider, or installer ran' "$(cat "$PROBE_LOG")" ''

# A real Zsh, when installed, reads a present file and accepts a missing one.
if [ -n "$REAL_ZSH" ]; then
    apply_new runtime --modules shell.zsh.local
    OUTPUT=$(HOME="$CASE_HOME" "$REAL_ZSH" -fc 'source "$HOME/.zshrc"; print -r -- "status=$?"' 2>&1)
    STATUS=$?
    check_equal 'a missing local file is not an error' "$OUTPUT" 'status=0'
    mkdir -p "$CASE_HOME/.config/zsh"
    printf 'LOCAL_VALUE=loaded\n' > "$CASE_HOME/.config/zsh/local.zsh"
    OUTPUT=$(HOME="$CASE_HOME" "$REAL_ZSH" -fc 'source "$HOME/.zshrc"; print -r -- "$LOCAL_VALUE"' 2>&1)
    STATUS=$?
    check_equal 'a present local file is sourced' "$OUTPUT" loaded

    # History: size, options, private mode, and an existing file that is kept.
    apply_new runtime-history --modules shell.zsh.history
    printf 'earlier command\n' > "$CASE_HOME/.zsh_history"
    chmod 644 "$CASE_HOME/.zsh_history"
    run_zsh 'print -r -- "$HISTSIZE $SAVEHIST $options[sharehistory] $options[extendedhistory] $options[histignorespace] $options[histignorealldups]"'
    check_equal 'history settings' "$OUTPUT" '100000 100000 on on on on'
    check_equal 'existing history becomes private' "$(mode_of "$CASE_HOME/.zsh_history")" 600
    # An interactive shell saves the file, which must keep entries and timestamps.
    printf ': 1700000001:1;echo first\n: 1700000002:0;echo second\n' > "$CASE_HOME/.zsh_history"
    OUTPUT=$(printf 'true typed\nexit\n' | HOME="$CASE_HOME" "$REAL_ZSH" -is 2>&1)
    STATUS=$?
    check_equal 'an interactive shell keeps old entries and timestamps' "$(head -n 2 "$CASE_HOME/.zsh_history")" $': 1700000001:1;echo first\n: 1700000002:0;echo second'
    check_equal 'an interactive shell saves its command with a timestamp' "$(grep -cE '^: [0-9]+:[0-9]+;true typed$' "$CASE_HOME/.zsh_history")" 1
    rm -f "$CASE_HOME/.zsh_history"
    (umask 000; run_zsh 'chmod() { :; }; true')
    check_equal 'new history is private' "$(mode_of "$CASE_HOME/.zsh_history")" 600
    rm -f "$CASE_HOME/.zsh_history"
    mkdir "$CASE_HOME/shared"
    chmod 755 "$CASE_HOME/shared"
    ln -s shared "$CASE_HOME/.zsh_history"
    run_zsh 'print -r -- "status=$?"'
    check_equal 'a folder behind the history link keeps its mode' "$OUTPUT $(mode_of "$CASE_HOME/shared")" 'status=0 755'

    # Completion: initialized once, cached per version, and no leaked variable.
    apply_new runtime-completion --modules shell.zsh.completion
    (umask 000; run_zsh 'true')
    check_equal 'a new completion cache folder is private' "$(mode_of "$CASE_HOME/.cache/zsh")" 700
    run_zsh 'print -r -- "$(( ${#_comps} > 0 )) ${+cache} $(bindkey "^[[Z") $(bindkey "^[[A")"'
    check_equal 'completion state and keys' "$OUTPUT" '1 0 "^[[Z" reverse-menu-complete "^[[A" up-line-or-history'
    check_equal 'completion cache' "$(find "$CASE_HOME/.cache/zsh" -name 'zcompdump-*' | wc -l | tr -d ' ')" 1

    apply_new runtime-aliases --modules shell.zsh.aliases
    run_zsh 'print -r -- "${#aliases[gswc]} $aliases[ll] $aliases[glog]"'
    check_equal 'aliases are defined' "$OUTPUT" '13 ls -lah git log --graph --decorate --oneline --all'
else
    printf 'note: zsh is not installed; the startup checks did not run\n'
fi

if [ "$failures" -ne 0 ]; then
    printf '%s of %s Zsh module checks failed\n' "$failures" "$checks" >&2
    exit 1
fi
printf '%s Zsh module checks passed\n' "$checks"

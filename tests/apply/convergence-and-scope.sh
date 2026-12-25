# Assertions for target scope, ordering, idempotency, and convergence.
for platform in macos debian; do
    home=$(new_home "${platform}-starship")
    printf 'unselected Zsh sentinel\n' > "$home/.zshrc"
    desired=$(render_desired "${platform}-starship" "$home" "" prompt.starship "" "$platform")
    expected_home="${TEST_ROOT}/homes/${platform}-starship-expected"
    cp -R "$home" "$expected_home"
    copy_target "$desired" "$expected_home" .config/starship.toml
    run_apply "$home" "$starship_targets" --modules prompt.starship --platform "$platform" --yes
    check_equal "${platform} Starship apply status" "$STATUS" 0
    check_contains "${platform} Starship apply success" 'Apply complete: 1 completed, 0 failed, 0 unattempted'
    check_equal "${platform} Starship invokes one target" "$((INVOCATIONS_AFTER - INVOCATIONS_BEFORE))" 1
    check_equal "${platform} Starship leaves .zshrc untouched" "$(<"$home/.zshrc")" 'unselected Zsh sentinel'
    if cmp -s "$desired/.config/starship.toml" "$home/.config/starship.toml"; then pass "${platform} Starship bytes match fresh render"; else fail "${platform} Starship bytes match fresh render"; fi
    check_equal "${platform} Starship changes only its target and required parents" \
        "$(home_snapshot "$home")" "$(home_snapshot "$expected_home")"

    OUTPUT=$(HOME="$home" "${PROJECT_ROOT}/bin/dotfiles" plan --modules prompt.starship --platform "$platform" 2>&1)
    STATUS=$?
    check_equal "${platform} successful apply makes plan converged" "$OUTPUT" 'No changes.'
    before=$(line_count "$APPLY_INVOCATION_LOG")
    run_apply "$home" "$starship_targets" --modules prompt.starship --platform "$platform" --yes
    check_equal "${platform} second apply status" "$STATUS" 0
    check_equal "${platform} second apply exact no-change" "$OUTPUT" 'No changes.'
    check_equal "${platform} second apply invokes no apply" "$INVOCATIONS_AFTER" "$before"
    run_apply "$home" "$starship_targets" --modules prompt.starship --platform "$platform"
    check_equal "${platform} no-change apply without --yes status" "$STATUS" 0
    check_equal "${platform} no-change apply without --yes output" "$OUTPUT" 'No changes.'
    check_equal "${platform} no-change apply without --yes does not invoke apply" "$INVOCATIONS_AFTER" "$before"
done

home=$(new_home add-selection)
run_apply "$home" "$(printf '%s\n' '.config/starship.toml' '.zshrc')" --modules shell.zsh --add prompt.starship --platform debian --yes
check_equal '--add apply status' "$STATUS" 0
check_contains '--add applies shared resolver selection' 'Apply complete: 2 completed, 0 failed, 0 unattempted'

reset_artifact
home=$(new_home autosuggestions)
run_apply "$home" "$autosuggestions_targets" --modules shell.zsh.autosuggestions --platform macos --yes
check_equal 'autosuggestions apply status' "$STATUS" 0
check_contains 'autosuggestions applies dependency targets' 'Apply complete: 2 completed, 0 failed, 0 unattempted'
check_equal 'autosuggestions invokes two targets' "$((INVOCATIONS_AFTER - INVOCATIONS_BEFORE))" 2
recent=$(tail -n 2 "$APPLY_INVOCATION_LOG")
check_equal 'autosuggestions target order' "$recent" "$(printf 'apply\t.config/zsh/autosuggestions.zsh\napply\t.zshrc')"

for platform in macos debian; do
    reset_artifact
    home=$(new_home "${platform}-profile")
    desired=$(render_desired "${platform}-profile" "$home" shell.minimal "" "" "$platform")
    expected_home="${TEST_ROOT}/homes/${platform}-profile-expected"
    cp -R "$home" "$expected_home"
    copy_target "$desired" "$expected_home" .config/starship.toml
    copy_target "$desired" "$expected_home" .config/zsh/autosuggestions.zsh
    copy_target "$desired" "$expected_home" .zshrc
    run_apply "$home" "$profile_targets" --profile shell.minimal --platform "$platform" --yes
    check_equal "${platform} profile apply status" "$STATUS" 0
    check_contains "${platform} profile success count" 'Apply complete: 3 completed, 0 failed, 0 unattempted'
    check_equal "${platform} profile invokes three targets" "$((INVOCATIONS_AFTER - INVOCATIONS_BEFORE))" 3
    check_equal "${platform} profile target order" "$(tail -n 3 "$APPLY_INVOCATION_LOG")" "$(printf 'apply\t.config/starship.toml\napply\t.config/zsh/autosuggestions.zsh\napply\t.zshrc')"
    check_equal "${platform} profile changes only planned targets and required parents" \
        "$(home_snapshot "$home")" "$(home_snapshot "$expected_home")"
done

reset_artifact
home=$(new_home mixed)
desired=$(render_desired mixed "$home" shell.minimal "" "" debian)
copy_target "$desired" "$home" .config/zsh/autosuggestions.zsh
printf 'outdated Zsh\n' > "$home/.zshrc"
run_apply "$home" "$profile_targets" --profile shell.minimal --platform debian --yes
check_equal 'mixed apply status' "$STATUS" 0
check_contains 'mixed applies only two changed targets' 'Apply complete: 2 completed, 0 failed, 0 unattempted'
check_equal 'mixed invokes only changed targets' "$((INVOCATIONS_AFTER - INVOCATIONS_BEFORE))" 2
check_equal 'mixed changed target order' "$(tail -n 2 "$APPLY_INVOCATION_LOG")" "$(printf 'apply\t.config/starship.toml\napply\t.zshrc')"

reset_artifact
home=$(new_home narrower)
run_apply "$home" "$profile_targets" --profile shell.minimal --platform debian --yes
optional_before=$(cksum "$home/.config/starship.toml" "$home/.config/zsh/autosuggestions.zsh")
run_apply "$home" "$zsh_targets" --modules shell.zsh --platform debian --yes
check_equal 'narrower Zsh apply status' "$STATUS" 0
check_contains 'narrower Zsh applies one target' 'Apply complete: 1 completed, 0 failed, 0 unattempted'
check_equal 'narrower Zsh invokes only .zshrc' "$(tail -n 1 "$APPLY_INVOCATION_LOG")" $'apply\t.zshrc'
check_equal 'narrower Zsh preserves omitted files' "$(cksum "$home/.config/starship.toml" "$home/.config/zsh/autosuggestions.zsh")" "$optional_before"
check_not_contains 'narrower Zsh output omits Starship target' 'chezmoi:target:.config/starship.toml'
check_not_contains 'narrower Zsh output omits autosuggestions target' 'chezmoi:target:.config/zsh/autosuggestions.zsh'

# Assertions for the macOS workstation profiles, the remote profile, standalone Git on both platforms, and the real Git include.
step_git=$'create vcs.git chezmoi:target:.config/git/dotfiles-baseline.inc\n   source: home/dot_config/git/dotfiles-baseline.inc\n   network: no; privilege: none'
step_suggest=$'create shell.zsh.autosuggestions chezmoi:target:.config/zsh/autosuggestions.zsh\n   source: home/dot_config/zsh/autosuggestions.zsh\n   network: no; privilege: none'
step_zsh=$'create shell.zsh chezmoi:target:.zshrc\n   source: home/dot_zshrc.tmpl\n   network: no; privilege: none'
fragment_bytes=$'[init]\n    defaultBranch = main'

# The case platform is explicit, and apply reads no terminal.
for workstation_case in personal personal-git git git-debian remote; do
    render_additional=
    platform=macos
    case "$workstation_case" in
        personal)
            selection=(--profile personal.workstation)
            render_profile=personal.workstation
            render_modules=
            targets=$autosuggestions_targets
            target_count=2
            expected=$(printf 'Prerequisites: satisfied\nPlan: 2 configuration changes for macos\n\n1. %s\n\n2. %s' "$step_suggest" "$step_zsh")
            ;;
        personal-git)
            selection=(--profile personal.workstation --add vcs.git)
            render_profile=personal.workstation
            render_modules=
            render_additional=vcs.git
            targets=$personal_git_targets
            target_count=3
            expected=$(printf 'Prerequisites: satisfied\nPlan: 3 configuration changes for macos\n\n1. %s\n\n2. %s\n\n3. %s' "$step_git" "$step_suggest" "$step_zsh")
            ;;
        git|git-debian)
            [ "$workstation_case" = git ] || platform=debian
            selection=(--modules vcs.git)
            render_profile=
            render_modules=vcs.git
            targets=$git_targets
            target_count=1
            expected=$(printf 'Prerequisites: satisfied\nPlan: 1 configuration change for %s\n\n1. %s' "$platform" "$step_git")
            ;;
        remote)
            platform=debian
            selection=(--profile development.remote)
            render_profile=development.remote
            render_modules=
            targets=$git_targets
            target_count=1
            expected=$(printf 'Prerequisites: satisfied\nPlan: 1 configuration change for debian\n\n1. %s' "$step_git")
            ;;
    esac

    reset_artifact
    home=$(new_home "workstation-${workstation_case}")
    export DOTFILES_EXPECTED_PLAN_TARGETS=$targets
    export DOTFILES_EXPECTED_APPLY_TARGETS=$targets
    OUTPUT=$(HOME="$home" "${PROJECT_ROOT}/bin/dotfiles" plan "${selection[@]}" --platform "$platform" 2>&1)
    STATUS=$?
    check_equal "${workstation_case} plan status" "$STATUS" 0
    check_equal "${workstation_case} plan lists exactly the owned targets" "$OUTPUT" "$expected"

    desired=$(render_desired "workstation-${workstation_case}" "$home" "$render_profile" "$render_modules" "$render_additional" "$platform")
    expected_home="${TEST_ROOT}/homes/workstation-${workstation_case}-expected"
    cp -R "$home" "$expected_home"
    while IFS= read -r target; do
        copy_target "$desired" "$expected_home" "$target"
    done <<< "$targets"
    expected_order=$(while IFS= read -r target; do printf 'apply\t%s\n' "$target"; done <<< "$targets")

    run_apply "$home" "$targets" "${selection[@]}" --platform "$platform" --yes < /dev/null
    check_equal "${workstation_case} apply status" "$STATUS" 0
    check_contains "${workstation_case} apply success count" "Apply complete: ${target_count} completed, 0 failed, 0 unattempted"
    check_equal "${workstation_case} apply invokes only owned targets in order" "$(tail -n "$target_count" "$APPLY_INVOCATION_LOG")" "$expected_order"
    check_equal "${workstation_case} apply changes only planned targets and required parents" \
        "$(home_snapshot "$home")" "$(home_snapshot "$expected_home")"
    if [ "$workstation_case" = personal ]; then
        check_equal 'personal workstation leaves the Git directory absent' "$([ -e "$home/.config/git" ] && printf present || printf absent)" absent
    else
        check_equal "${workstation_case} Git fragment holds only the baseline setting" "$(<"$home/.config/git/dotfiles-baseline.inc")" "$fragment_bytes"
    fi

    OUTPUT=$(HOME="$home" "${PROJECT_ROOT}/bin/dotfiles" plan "${selection[@]}" --platform "$platform" 2>&1)
    STATUS=$?
    check_equal "${workstation_case} second plan is converged" "$OUTPUT" 'No changes.'
    before=$(line_count "$APPLY_INVOCATION_LOG")
    run_apply "$home" "$targets" "${selection[@]}" --platform "$platform" --yes < /dev/null
    check_equal "${workstation_case} second apply exact no-change" "$OUTPUT" 'No changes.'
    check_equal "${workstation_case} second apply invokes no apply" "$INVOCATIONS_AFTER" "$before"
done
check_same_bytes 'Git fragment is byte-identical on macOS and Debian' \
    "${TEST_ROOT}/homes/workstation-git/${git_targets}" "${TEST_ROOT}/homes/workstation-git-debian/${git_targets}"

# A workstation profile after shell.minimal keeps retained files and replaces only the Zsh target.
reset_artifact
home=$(new_home workstation-after-minimal)
run_apply "$home" "$profile_targets" --profile shell.minimal --platform macos --yes
check_equal 'minimal profile apply status before workstation' "$STATUS" 0
starship_before=$(cksum "$home/.config/starship.toml")
run_apply "$home" "$personal_git_targets" --profile personal.workstation --add vcs.git --platform macos --yes
check_equal 'personal with Git after minimal status' "$STATUS" 0
check_contains 'personal with Git after minimal applies two changed targets' 'Apply complete: 2 completed, 0 failed, 0 unattempted'
check_equal 'personal with Git after minimal invokes only Git and Zsh targets' "$(tail -n 2 "$APPLY_INVOCATION_LOG")" "$(printf 'apply\t.config/git/dotfiles-baseline.inc\napply\t.zshrc')"
check_equal 'personal with Git after minimal retains the Starship file' "$(cksum "$home/.config/starship.toml")" "$starship_before"
OUTPUT=$(<"$home/.zshrc")
check_contains 'personal with Git Zsh target keeps autosuggestions activation' 'source -- "$HOME/.config/zsh/autosuggestions.zsh"'
check_not_contains 'personal with Git Zsh target drops unselected Starship activation' 'starship init zsh'

# Missing Git fails prerequisite validation before any mutation or probe execution.
nogit_bin="${TEST_ROOT}/no-git-bin"
mkdir "$nogit_bin"
ln -s /usr/bin/* /bin/* "$nogit_bin/" 2>/dev/null
ln -sf "$PROBE_BIN"/* "$nogit_bin/"
rm -f "$nogit_bin/git"
check_equal 'Git-free fixture PATH exposes no Git executable' "$(PATH=$nogit_bin; command -v git || printf none)" none
saved_path=$PATH
for missing_case in personal-git git git-debian remote; do
    platform=macos
    case "$missing_case" in
        personal-git) selection=(--profile personal.workstation --add vcs.git); targets=$personal_git_targets ;;
        git) selection=(--modules vcs.git); targets=$git_targets ;;
        git-debian) selection=(--modules vcs.git); targets=$git_targets; platform=debian ;;
        remote) selection=(--profile development.remote); targets=$git_targets; platform=debian ;;
    esac
    home=$(new_home "missing-git-${missing_case}")
    printf 'unselected Zsh sentinel\n' > "$home/.zshrc"
    probe_before=$(line_count "$PROBE_LOG")
    PATH=$nogit_bin
    run_apply "$home" "$targets" "${selection[@]}" --platform "$platform" --yes
    PATH=$saved_path
    check_equal "${missing_case} apply without Git status" "$STATUS" 5
    check_contains "${missing_case} apply names the missing Git command" "error: module vcs.git requires command git on ${platform}"
    check_contains "${missing_case} apply asks for outside provisioning" 'Provide the missing prerequisites outside this project, then run dotfiles apply again.'
    check_zero_mutation "${missing_case} apply without Git changes nothing and invokes no apply"
    check_equal "${missing_case} apply without Git leaves .zshrc untouched" "$(<"$home/.zshrc")" 'unselected Zsh sentinel'
    check_equal "${missing_case} apply without Git runs no instrumented probe" "$(line_count "$PROBE_LOG")" "$probe_before"
    OUTPUT=$(HOME="$home" PATH="$nogit_bin" "${PROJECT_ROOT}/bin/dotfiles" plan "${selection[@]}" --platform "$platform" 2>&1)
    STATUS=$?
    check_equal "${missing_case} plan without Git status" "$STATUS" 5
    check_contains "${missing_case} plan names the missing Git command" "error: module vcs.git requires command git on ${platform}"
done
export DOTFILES_EXPECTED_PLAN_TARGETS=$autosuggestions_targets
home=$(new_home missing-git-personal)
OUTPUT=$(HOME="$home" PATH="$nogit_bin" "${PROJECT_ROOT}/bin/dotfiles" plan --profile personal.workstation --platform macos 2>&1)
STATUS=$?
check_equal 'personal workstation plan does not require Git' "$STATUS" 0
check_contains 'personal workstation plan without Git lists its two targets' 'Plan: 2 configuration changes for macos'

# Real Git reads the fragment through a user-owned include under an alternate XDG directory.
check_equal 'genuine Git was found before the probes shadowed PATH' "$([ -n "$REAL_GIT" ] && [ -x "$REAL_GIT" ] && printf found || printf missing)" found
case "$REAL_GIT" in
    "$PROBE_BIN"/*) STATUS=1; OUTPUT='the Git path is an instrumented probe'; fail 'genuine Git is not an instrumented probe' ;;
    *) pass 'genuine Git is not an instrumented probe' ;;
esac
if [ -n "$REAL_GIT" ] && [ -x "$REAL_GIT" ]; then
    reset_artifact
    probe_before=$(line_count "$PROBE_LOG")
    xdg_alt="${TEST_ROOT}/alternate-xdg"
    home=$(new_home git-include)
    mkdir -p "$xdg_alt/git" "${TEST_ROOT}/git-repos"
    printf '%s\n' '[include]' '    path = ~/.config/git/dotfiles-baseline.inc' > "$xdg_alt/git/config"
    printf '%s\n' '[core]' '    abbrev = 12' > "$home/.gitconfig"
    cp "$xdg_alt/git/config" "${TEST_ROOT}/user-xdg-config.before"
    cp "$home/.gitconfig" "${TEST_ROOT}/user-gitconfig.before"
    xdg_snapshot_before=$(home_snapshot "$xdg_alt")
    fragment="${home}/.config/git/dotfiles-baseline.inc"
    git_run=(env -i "HOME=$home" "XDG_CONFIG_HOME=$xdg_alt" "TMPDIR=$TMPDIR"
        GIT_CONFIG_NOSYSTEM=1 "GIT_CEILING_DIRECTORIES=$TEST_ROOT"
        "PATH=$(dirname -- "$REAL_GIT"):/usr/bin:/bin" "$REAL_GIT" -C "${TEST_ROOT}/git-repos")

    git_version=$("${git_run[@]}" --version)
    git_number=${git_version#git version }
    IFS=. read -r git_major git_minor git_rest <<< "$git_number"
    git_supported=no
    if [ "$git_major" -gt 2 ] || { [ "$git_major" -eq 2 ] && [ "$git_minor" -ge 28 ]; }; then git_supported=yes; fi
    check_equal 'exercised Git supports init.defaultBranch' "$git_supported" yes

    OUTPUT=$("${git_run[@]}" config --includes --show-origin --get init.defaultBranch 2>&1)
    STATUS=$?
    check_equal 'include is inert before apply status' "$STATUS" 1
    check_equal 'include is inert before apply output' "$OUTPUT" ''

    saved_xdg=${XDG_CONFIG_HOME-__unset__}
    export XDG_CONFIG_HOME=$xdg_alt
    run_apply "$home" "$git_targets" --modules vcs.git --platform macos --yes
    if [ "$saved_xdg" = __unset__ ]; then unset XDG_CONFIG_HOME; else export XDG_CONFIG_HOME=$saved_xdg; fi
    check_equal 'Git-only apply status with alternate XDG' "$STATUS" 0
    check_contains 'Git-only apply completes one target' 'Apply complete: 1 completed, 0 failed, 0 unattempted'
    check_equal 'fragment is written under home, not the alternate XDG directory' "$(<"$fragment")" "$fragment_bytes"
    if cmp -s "${PROJECT_ROOT}/home/dot_config/git/dotfiles-baseline.inc" "$fragment"; then pass 'fragment bytes match the owned source'; else fail 'fragment bytes match the owned source'; fi
    check_equal 'apply adds nothing else under the home Git directory' "$(find "$home/.config/git" -type f | LC_ALL=C sort)" "$fragment"
    check_equal 'apply leaves the alternate XDG directory unchanged' "$(home_snapshot "$xdg_alt")" "$xdg_snapshot_before"
    if cmp -s "$xdg_alt/git/config" "${TEST_ROOT}/user-xdg-config.before"; then pass 'user-owned XDG Git file is byte-for-byte unchanged by apply'; else fail 'user-owned XDG Git file is byte-for-byte unchanged by apply'; fi
    if cmp -s "$home/.gitconfig" "${TEST_ROOT}/user-gitconfig.before"; then pass 'user-owned home Git file is byte-for-byte unchanged by apply'; else fail 'user-owned home Git file is byte-for-byte unchanged by apply'; fi

    OUTPUT=$("${git_run[@]}" config --includes --show-origin --get init.defaultBranch 2>&1)
    STATUS=$?
    check_equal 'real Git reports the fragment as the setting origin' "$OUTPUT" "file:${fragment}"$'\t'main
    "${git_run[@]}" init --quiet "${TEST_ROOT}/git-repos/included" >/dev/null 2>&1
    OUTPUT=$("${git_run[@]}" -C "${TEST_ROOT}/git-repos/included" symbolic-ref --short HEAD 2>&1)
    STATUS=$?
    check_equal 'git init uses main from the included fragment' "$OUTPUT" main

    printf '%s\n' '' '[init]' '    defaultBranch = trunk' >> "$xdg_alt/git/config"
    OUTPUT=$("${git_run[@]}" config --includes --show-origin --get init.defaultBranch 2>&1)
    STATUS=$?
    check_equal 'later explicit fixture setting wins and names its own file' "$OUTPUT" "file:${xdg_alt}/git/config"$'\t'trunk
    OUTPUT=$("${git_run[@]}" config --includes --show-origin --get-all init.defaultBranch 2>&1)
    STATUS=$?
    check_equal 'include order keeps the fragment before the later override' "$OUTPUT" "$(printf 'file:%s\tmain\nfile:%s/git/config\ttrunk' "$fragment" "$xdg_alt")"
    "${git_run[@]}" init --quiet "${TEST_ROOT}/git-repos/overridden" >/dev/null 2>&1
    OUTPUT=$("${git_run[@]}" -C "${TEST_ROOT}/git-repos/overridden" symbolic-ref --short HEAD 2>&1)
    STATUS=$?
    check_equal 'git init uses the later override' "$OUTPUT" trunk

    OUTPUT=$(HOME="$home" "${PROJECT_ROOT}/bin/dotfiles" plan --modules vcs.git --platform macos 2>&1)
    STATUS=$?
    check_equal 'Git-only plan stays converged after the user override' "$OUTPUT" 'No changes.'
    check_equal 'real Git fixture runs no instrumented probe' "$(line_count "$PROBE_LOG")" "$probe_before"
fi
reset_artifact

#!/usr/bin/env bash

# Regression suite for the remote-host contract (ADR 0016). It covers
# scripts/check-remote-host-contract.sh, detect_platform in lib/cli/common.sh, and
# the headless rule for remote profiles.

set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
GUARD="${PROJECT_ROOT}/scripts/check-remote-host-contract.sh"
CLI="${PROJECT_ROOT}/bin/dotfiles"
ADR=docs/adr/0016-define-remote-development-host-contract.md
WORK=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-remote-contract.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT

checks=0
failures=0

expect() {
    expected=$1
    label=$2
    shift 2
    checks=$((checks + 1))
    output=$("$@" 2>&1)
    status=$?
    if { [ "$expected" = pass ] && [ "$status" -ne 0 ]; } ||
        { [ "$expected" = fail ] && [ "$status" -eq 0 ]; }; then
        failures=$((failures + 1))
        printf 'not ok: %s (status %s)\n%s\n' "$label" "$status" "$output" >&2
    fi
}

# reject <label> <error-text> <command...>: the command must fail AND print the
# expected diagnostic, so an unrelated failure cannot pass as a rejection.
reject() {
    label=$1
    text=$2
    shift 2
    checks=$((checks + 1))
    output=$("$@" 2>&1)
    status=$?
    if [ "$status" -eq 0 ] || ! printf '%s' "$output" | grep -Fq -- "$text"; then
        failures=$((failures + 1))
        printf 'not ok: %s (status %s, wanted: %s)\n%s\n' "$label" "$status" "$text" "$output" >&2
    fi
}

# Build a disposable root with the production catalog, the record template, the
# ADR, and its index. The fixture lives outside tests/, so its catalog data
# cannot be mistaken for production data.
new_root() {
    root="${WORK}/$1"
    mkdir -p "${root}/docs/adr" "${root}/lib"
    cp -R "${PROJECT_ROOT}/.chezmoidata" "${root}/.chezmoidata"
    cp "${PROJECT_ROOT}/lib/catalog-records.tmpl" "${root}/lib/"
    cp "${PROJECT_ROOT}/${ADR}" "${root}/${ADR}"
    cp "${PROJECT_ROOT}/docs/adr/README.md" "${root}/docs/adr/README.md"
}

# module <root> <platforms-literal> <sources-literal> [indent] writes one module.
module() {
    indent=${4:-}
    {
        printf '[dotfiles.modules."x.y"]\n'
        printf '%sschema = 1\n%sid = "x.y"\n%sname = "X"\n%ssummary = "X"\n' "$indent" "$indent" "$indent" "$indent"
        printf '%sdocs = "docs/modules/x/y.md"\n%splatforms = %s\n' "$indent" "$indent" "$2"
        printf '%sdepends = []\n%sconflicts = []\n%sexclusive_group = ""\n' "$indent" "$indent" "$indent"
        printf '%shome.chezmoi.sources = %s\n' "$indent" "$3"
    } >"${WORK}/$1/.chezmoidata/modules/y.toml"
}

run_guard() { DOTFILES_REMOTE_CONTRACT_ROOT="${WORK}/$1" bash "$GUARD"; }

expect pass "repository passes" bash "$GUARD"

new_root safe
module safe '["macos", "debian"]' '["home/dot_config/git/dotfiles-baseline.inc"]'
expect pass "debian module with an ordinary target" run_guard safe

n=0
for source in home/dot_ssh/config home/private_dot_ssh/authorized_keys \
    home/exact_dot_ssh/exact_config.d/x home/dot_profile.tmpl \
    home/dot_bashrc home/dot_zshenv home/dot_zlogout home/dot_k5login \
    home/dot_login home/dot_config/systemd/user/x.service \
    home/dot_config/environment.d/x.conf home/dot_local/share/systemd/user/x.service \
    home/private_dot_gnupg/gpg.conf home/dot_bash_profile home/dot_bash_login \
    home/dot_bash_logout home/dot_zprofile home/dot_zlogin home/dot_cshrc \
    home/dot_rhosts home/dot_shosts home/dot_pam_environment; do
    n=$((n + 1))
    new_root "bad-$n"
    module "bad-$n" '["debian"]' "[\"${source}\"]"
    reject "debian module owning ${source}" 'touches connectivity-sensitive' run_guard "bad-$n"
done

# Directory sources and ancestors of a protected target.
for source in home home/dot_config home/dot_local home/dot_local/share home/exact_dot_config/; do
    n=$((n + 1))
    new_root "bad-$n"
    module "bad-$n" '["debian"]' "[\"${source}\"]"
    reject "debian module owning the ancestor ${source}" 'touches connectivity-sensitive' run_guard "bad-$n"
done

# Formatting of the manifest text cannot hide a platform claim.
new_root indented
module indented '["debian"]' '["home/dot_ssh/config"]' '    '
reject "indented keys" 'touches connectivity-sensitive' run_guard indented
new_root single-quoted
module single-quoted "['debian']" "['home/dot_ssh/config']"
reject "single-quoted values" 'touches connectivity-sensitive' run_guard single-quoted
new_root multi-line
module multi-line '[
  "macos",
  "debian",
]' '["home/dot_ssh/config"]'
reject "multi-line platform array" 'touches connectivity-sensitive' run_guard multi-line

new_root macos-only
module macos-only '["macos"]' '["home/dot_ssh/config"]'
expect pass "macos-only module is outside the debian rule" run_guard macos-only

new_root zshrc
module zshrc '["debian"]' '["home/dot_zshrc.tmpl"]'
expect pass "an interactive-only file is not protected" run_guard zshrc

# Fail closed.
new_root no-modules
rm -rf "${WORK}/no-modules/.chezmoidata/modules"
reject "catalog without modules" 'no module records were found' run_guard no-modules
new_root no-template
rm "${WORK}/no-template/lib/catalog-records.tmpl"
reject "missing record template" 'lib/catalog-records.tmpl is missing' run_guard no-template
reject "missing chezmoi" 'chezmoi is required' env DOTFILES_CHEZMOI_BIN=/nonexistent/chezmoi \
    DOTFILES_REMOTE_CONTRACT_ROOT="${WORK}/safe" bash "$GUARD"

new_root no-adr
rm "${WORK}/no-adr/${ADR}"
reject "missing ADR" 'is missing' run_guard no-adr
new_root no-section
grep -v '^### Connectivity safety' "${PROJECT_ROOT}/${ADR}" >"${WORK}/no-section/${ADR}"
reject "ADR without the connectivity section" 'must contain: ### Connectivity safety' run_guard no-section
new_root no-index
grep -v '0016-define-remote' "${PROJECT_ROOT}/docs/adr/README.md" >"${WORK}/no-index/docs/adr/README.md"
reject "ADR missing from the index" 'must contain: [0016]' run_guard no-index
new_root leak
printf '\nReach it at 192.0.2.10.\n' >>"${WORK}/leak/${ADR}"
reject "address literal in the ADR" 'address literal' run_guard leak
new_root leak-name
printf '\nThe host is ai-runner-01.\n' >>"${WORK}/leak-name/${ADR}"
reject "private host name in the ADR" 'address literal or a private host name' run_guard leak-name

# Host-name reads in code and templates.
new_root hostname
printf 'name=$(uname -n)\n' >"${WORK}/hostname/lib/x.sh"
reject "library code reading a host name" 'reads a host name' run_guard hostname
new_root template-host
mkdir -p "${WORK}/template-host/home/.chezmoitemplates"
printf '{{ if eq .chezmoi.hostname "x" }}y{{ end }}\n' >"${WORK}/template-host/home/.chezmoitemplates/t"
reject "hidden template branching on the host name" 'reads a host name' run_guard template-host
new_root home-host
mkdir -p "${WORK}/home-host/home"
printf '{{ .chezmoi.fqdnHostname }}\n' >"${WORK}/home-host/home/dot_x.tmpl"
reject "home template reading a host name" 'reads a host name' run_guard home-host

new_root tcsh
module tcsh '["debian"]' '["home/dot_tcshrc"]'
reject "debian module owning .tcshrc" '.tcshrc' run_guard tcsh
new_root env-host
mkdir -p "${WORK}/env-host/lib"
printf 'name=${HOST}\n' >"${WORK}/env-host/lib/x.sh"
reject "library code expanding HOST" 'reads a host name' run_guard env-host
new_root env-lookup
printf 'v = os.environ.get("HOST")\n' >"${WORK}/env-lookup/lib/x.py"
reject "library code looking up the HOST variable" 'reads a host name' run_guard env-lookup
new_root env-lookup-go
mkdir -p "${WORK}/env-lookup-go/home"
printf '{{ env "HOSTNAME" }}\n' >"${WORK}/env-lookup-go/home/dot_x.tmpl"
reject "template env lookup of HOSTNAME" 'reads a host name' run_guard env-lookup-go
new_root env-lookup-host
mkdir -p "${WORK}/env-lookup-host/home"
printf '{{ env "HOST" }}\n' >"${WORK}/env-lookup-host/home/dot_x.tmpl"
reject "template env lookup of HOST" 'reads a host name' run_guard env-lookup-host

# Platform detection reads only the os-release data. Every source of a host name
# is stubbed, and the kernel name is fixed so that the cases also run on macOS.
detect_with() {
    (
        FAKE_HOST=$1
        HOST=$1
        HOSTNAME=$1
        uname() { if [ "${1:-}" = -s ]; then printf 'Linux\n'; else printf '%s\n' "$FAKE_HOST"; fi; }
        hostname() { printf '%s\n' "$FAKE_HOST"; }
        # shellcheck source=../lib/cli/common.sh
        source "${PROJECT_ROOT}/lib/cli/common.sh"
        detect_platform "${WORK}/os-release/$2"
    )
}

# expect_detection <status> <output> <host-name> <fixture>
expect_detection() {
    checks=$((checks + 1))
    output=$(detect_with "$3" "$4" 2>&1)
    status=$?
    if [ "$status" -ne "$1" ] || [ "$output" != "$2" ]; then
        failures=$((failures + 1))
        printf 'not ok: %s os-release on host %s (status %s)\n%s\n' "$4" "$3" "$status" "$output" >&2
    fi
}

mkdir "${WORK}/os-release"
printf 'PRETTY_NAME="Debian GNU/Linux"\nID=debian\n' >"${WORK}/os-release/debian"
printf 'PRETTY_NAME="Ubuntu"\nID=ubuntu\nID_LIKE=debian\n' >"${WORK}/os-release/ubuntu"
printf 'PRETTY_NAME="Kali GNU/Linux"\nID=kali\nID_LIKE=debian\n' >"${WORK}/os-release/kali"
printf 'PRETTY_NAME="Fedora Linux"\nID=fedora\n' >"${WORK}/os-release/fedora"
for name in fedora macos; do
    for member in debian ubuntu kali; do
        expect_detection 0 debian "$name" "$member"
    done
done
for name in debian ubuntu kali; do
    expect_detection 3 'error: unsupported operating system' "$name" fedora
done
expect_detection 3 'error: unsupported operating system' debian missing

# A remote profile must not reach a module that breaks the headless rules. The
# catalog has no marker for a remote profile, so every profile that supports
# debian counts as one, except shell.minimal, which the ADR exempts by name.
# Each profile is resolved, so a dependency cannot hide a module.
HEADLESS_FORBIDDEN='shell.zsh shell.zsh.autosuggestions prompt.starship'

# check_headless <source-root>: report every violation, not only the first.
check_headless() {
    headless_status=0
    remote_seen=no
    listed=$(DOTFILES_SOURCE_DIR="$1" "$CLI" profile list --platform debian) || return 1
    while IFS=$'\t' read -r profile _; do
        [ "$profile" != shell.minimal ] || continue
        [ "$profile" != development.remote ] || remote_seen=yes
        if ! resolved=$(DOTFILES_SOURCE_DIR="$1" "$CLI" resolve --profile "$profile" --platform debian); then
            printf 'profile %s does not resolve on debian\n' "$profile"
            headless_status=1
            continue
        fi
        for forbidden in $HEADLESS_FORBIDDEN; do
            if printf '%s\n' "$resolved" | grep -Fxq -- "$forbidden"; then
                printf 'profile %s reaches %s, which breaks the headless rules\n' "$profile" "$forbidden"
                headless_status=1
            fi
        done
    done <<< "$listed"
    if [ "$remote_seen" = no ]; then
        printf 'development.remote is not listed for debian\n'
        headless_status=1
    fi
    return "$headless_status"
}

# replace_line <root> <manifest> <old-line> <new-line>: fail when nothing matches,
# so a changed manifest cannot turn a fixture into a copy of production.
replace_line() {
    manifest="${WORK}/$1/.chezmoidata/$2"
    if ! grep -Fxq -- "$3" "$manifest"; then
        failures=$((failures + 1))
        printf 'not ok: fixture %s has no line: %s\n' "$1" "$3" >&2
        return
    fi
    awk -v old="$3" -v new="$4" '$0 == old { $0 = new } { print }' "$manifest" >"${WORK}/manifest"
    cp "${WORK}/manifest" "$manifest"
}

expect pass "production remote profiles are headless" check_headless "$PROJECT_ROOT"

# The fixtures name the modules again, so removing one from the list above fails.
REMOTE=profiles/development/remote.toml
for forbidden in shell.zsh shell.zsh.autosuggestions prompt.starship; do
    new_root "headless-${forbidden}"
    replace_line "headless-${forbidden}" "$REMOTE" 'modules = ["vcs.git"]' "modules = [\"vcs.git\", \"${forbidden}\"]"
    reject "remote profile requesting ${forbidden}" \
        "profile development.remote reaches ${forbidden}, which breaks" check_headless "${WORK}/headless-${forbidden}"
done

new_root headless-dependency
replace_line headless-dependency modules/vcs/git.toml 'depends = []' 'depends = ["shell.zsh"]'
reject "remote profile reaching shell.zsh through a dependency" \
    'profile development.remote reaches shell.zsh, which breaks' check_headless "${WORK}/headless-dependency"

# A profile added later is covered without a change to this test.
new_root headless-later
sed -e 's/development\.remote/x.y/g' -e 's|development/remote|x/y|' -e 's/"vcs\.git"/"prompt.starship"/' \
    "${PROJECT_ROOT}/.chezmoidata/${REMOTE}" >"${WORK}/later.toml"
mkdir "${WORK}/headless-later/.chezmoidata/profiles/x"
cp "${WORK}/later.toml" "${WORK}/headless-later/.chezmoidata/profiles/x/y.toml"
reject "later debian profile requesting prompt.starship" \
    'profile x.y reaches prompt.starship, which breaks' check_headless "${WORK}/headless-later"

new_root headless-missing
rm "${WORK}/headless-missing/.chezmoidata/${REMOTE}"
reject "catalog without the remote profile" \
    'development.remote is not listed for debian' check_headless "${WORK}/headless-missing"

if [ "$failures" -ne 0 ]; then
    printf '%s of %s remote-host contract checks failed\n' "$failures" "$checks" >&2
    exit 1
fi
printf '%s remote-host contract checks passed\n' "$checks"

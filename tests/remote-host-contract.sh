#!/usr/bin/env bash

# Regression suite for scripts/check-remote-host-contract.sh (ADR 0016).

set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
GUARD="${PROJECT_ROOT}/scripts/check-remote-host-contract.sh"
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
    home/private_dot_gnupg/gpg.conf; do
    n=$((n + 1))
    new_root "bad-$n"
    module "bad-$n" '["debian"]' "[\"${source}\"]"
    expect fail "debian module owning ${source}" run_guard "bad-$n"
done

# Directory sources and ancestors of a protected target.
for source in home home/dot_config home/dot_local home/dot_local/share home/exact_dot_config/; do
    n=$((n + 1))
    new_root "bad-$n"
    module "bad-$n" '["debian"]' "[\"${source}\"]"
    expect fail "debian module owning the ancestor ${source}" run_guard "bad-$n"
done

# Formatting of the manifest text cannot hide a platform claim.
new_root indented
module indented '["debian"]' '["home/dot_ssh/config"]' '    '
expect fail "indented keys" run_guard indented
new_root single-quoted
module single-quoted "['debian']" "['home/dot_ssh/config']"
expect fail "single-quoted values" run_guard single-quoted
new_root multi-line
module multi-line '[
  "macos",
  "debian",
]' '["home/dot_ssh/config"]'
expect fail "multi-line platform array" run_guard multi-line

new_root macos-only
module macos-only '["macos"]' '["home/dot_ssh/config"]'
expect pass "macos-only module is outside the debian rule" run_guard macos-only

new_root zshrc
module zshrc '["debian"]' '["home/dot_zshrc.tmpl"]'
expect pass "an interactive-only file is not protected" run_guard zshrc

# Fail closed.
new_root no-modules
rm -rf "${WORK}/no-modules/.chezmoidata/modules"
expect fail "catalog without modules" run_guard no-modules
new_root no-template
rm "${WORK}/no-template/lib/catalog-records.tmpl"
expect fail "missing record template" run_guard no-template
expect fail "missing chezmoi" env DOTFILES_CHEZMOI_BIN=/nonexistent/chezmoi \
    DOTFILES_REMOTE_CONTRACT_ROOT="${WORK}/safe" bash "$GUARD"

new_root no-adr
rm "${WORK}/no-adr/${ADR}"
expect fail "missing ADR" run_guard no-adr
new_root no-section
grep -v '^### Connectivity safety' "${PROJECT_ROOT}/${ADR}" >"${WORK}/no-section/${ADR}"
expect fail "ADR without the connectivity section" run_guard no-section
new_root no-index
grep -v '0016-define-remote' "${PROJECT_ROOT}/docs/adr/README.md" >"${WORK}/no-index/docs/adr/README.md"
expect fail "ADR missing from the index" run_guard no-index
new_root leak
printf '\nReach it at 192.0.2.10.\n' >>"${WORK}/leak/${ADR}"
expect fail "address literal in the ADR" run_guard leak
new_root leak-name
printf '\nThe host is ai-runner-01.\n' >>"${WORK}/leak-name/${ADR}"
expect fail "private host name in the ADR" run_guard leak-name

# Host-name reads in code and templates.
new_root hostname
printf 'name=$(uname -n)\n' >"${WORK}/hostname/lib/x.sh"
expect fail "library code reading a host name" run_guard hostname
new_root template-host
mkdir -p "${WORK}/template-host/home/.chezmoitemplates"
printf '{{ if eq .chezmoi.hostname "x" }}y{{ end }}\n' >"${WORK}/template-host/home/.chezmoitemplates/t"
expect fail "hidden template branching on the host name" run_guard template-host
new_root home-host
mkdir -p "${WORK}/home-host/home"
printf '{{ .chezmoi.fqdnHostname }}\n' >"${WORK}/home-host/home/dot_x.tmpl"
expect fail "home template reading a host name" run_guard home-host

if [ "$failures" -ne 0 ]; then
    printf '%s of %s remote-host contract checks failed\n' "$failures" "$checks" >&2
    exit 1
fi
printf '%s remote-host contract checks passed\n' "$checks"

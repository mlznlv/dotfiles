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

# Build a disposable root: the ADR, its index, and one module manifest. The
# fixture lives outside tests/, so it cannot be mistaken for catalog data.
new_root() {
    root="${WORK}/$1"
    mkdir -p "${root}/docs/adr" "${root}/.chezmoidata/modules/x" "${root}/lib"
    cp "${PROJECT_ROOT}/${ADR}" "${root}/${ADR}"
    cp "${PROJECT_ROOT}/docs/adr/README.md" "${root}/docs/adr/README.md"
}

module() {
    printf '[dotfiles.modules."x.y"]\nplatforms = %s\nhome.chezmoi.sources = %s\n' "$2" "$3" \
        >"${WORK}/$1/.chezmoidata/modules/x/y.toml"
}

run_guard() { DOTFILES_REMOTE_CONTRACT_ROOT="${WORK}/$1" bash "$GUARD"; }

expect pass "repository passes" bash "$GUARD"

new_root safe
module safe '["macos", "debian"]' '["home/dot_config/git/dotfiles-baseline.inc"]'
expect pass "debian module with an ordinary target" run_guard safe

for source in home/dot_ssh/config home/private_dot_ssh/authorized_keys \
    home/exact_dot_ssh/exact_config.d/x home/dot_profile.tmpl \
    home/dot_bashrc home/dot_zshenv home/dot_config/systemd/user/x.service \
    home/dot_config/environment.d/x.conf home/private_dot_gnupg/gpg.conf; do
    new_root "bad-${source##*/}"
    module "bad-${source##*/}" '["debian"]' "[\"${source}\"]"
    expect fail "debian module owning ${source}" run_guard "bad-${source##*/}"
done

new_root macos-only
module macos-only '["macos"]' '["home/dot_ssh/config"]'
expect pass "macos-only module is outside the debian rule" run_guard macos-only

new_root zshrc
module zshrc '["debian"]' '["home/dot_zshrc.tmpl"]'
expect pass "an interactive-only file is not protected" run_guard zshrc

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

new_root hostname
printf 'name=$(uname -n)\n' >"${WORK}/hostname/lib/x.sh"
expect fail "platform code reading a host name" run_guard hostname

if [ "$failures" -ne 0 ]; then
    printf '%s of %s remote-host contract checks failed\n' "$failures" "$checks" >&2
    exit 1
fi
printf '%s remote-host contract checks passed\n' "$checks"

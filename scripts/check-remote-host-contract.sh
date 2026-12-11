#!/usr/bin/env bash

# Remote-host contract guard (ADR 0016). It fails closed when a module that
# supports `debian` owns a connectivity-sensitive home target, when executable
# or template code reads a host name, or when the ADR loses its required
# content or leaks private-looking data. The root can be overridden for tests.

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT=${DOTFILES_REMOTE_CONTRACT_ROOT:-$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)}
ADR=docs/adr/0016-define-remote-development-host-contract.md

fail() {
    printf 'error: remote-host contract: %s\n' "$1" >&2
    exit 1
}

require_text() {
    grep -Fq -- "$2" "${ROOT}/$1" || fail "$1 must contain: $2"
}

[ -f "${ROOT}/${ADR}" ] || fail "${ADR} is missing"
for text in '# ADR 0016: Define the remote development host contract' \
    '- Status: ' '- Date: ' '- Supersedes: None' '- Superseded by: None' \
    '### Ownership boundary' '### Candidate disposition' \
    '### Existing Debian-family modules' \
    '### Initial selection' '### Platforms' '### Headless and remote sessions' \
    '### Connectivity safety' '### Verification' '### Implementation split'; do
    require_text "$ADR" "$text"
done
require_text docs/adr/README.md '[0016](0016-define-remote-development-host-contract.md)'

# The ADR is public: no address literal and no runner host name.
if grep -Eiq '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|ai-runner' "${ROOT}/${ADR}"; then
    fail "${ADR} contains an address literal or a private host name"
fi

# Platform behavior is data, never a host name. Scan every executable and
# template tree, including hidden template directories. Besides the word
# "hostname", this catches `uname -n`, /etc/hosts, a $HOST expansion, and an
# env or getenv lookup of "HOST".
HOST_READS='hostname|uname -n|/etc/hosts|\$\{?HOST\}?([^A-Za-z0-9_]|$)|(env|environ|getenv)[^|;]*["'\'']HOST["'\'']'
for tree in lib bin home; do
    [ -d "${ROOT}/${tree}" ] || continue
    if grep -rEiq "$HOST_READS" "${ROOT}/${tree}"; then
        fail "${tree}/ reads a host name; platform differences must be data"
    fi
done

# Validate the resolved catalog records, not manifest text. A `debian` module
# may own no rendered home target that is protected, an ancestor of a protected
# target, or below one, until a superseding ADR accepts it. An empty rendered
# target is the home directory itself and conflicts with every protected one.
CHEZMOI=${DOTFILES_CHEZMOI_BIN:-chezmoi}
command -v "$CHEZMOI" >/dev/null 2>&1 || fail "chezmoi is required to read the catalog"
[ -r "${ROOT}/lib/catalog-records.tmpl" ] || fail "lib/catalog-records.tmpl is missing"
records=$("$CHEZMOI" --no-pager --no-tty --config /dev/null --config-format toml \
    --refresh-externals=never --source "$ROOT" \
    execute-template <"${ROOT}/lib/catalog-records.tmpl") ||
    fail "the catalog records cannot be rendered"

violations=$(printf '%s\n' "$records" | awk -F'\t' '
    function rendered(path,    n, parts, i, seg, out, changed) {
        sub(/^home\/?/, "", path)
        n = split(path, parts, "/")
        out = ""
        for (i = 1; i <= n; i++) {
            seg = parts[i]
            changed = 1
            while (changed) {
                changed = 0
                if (match(seg, /^(exact|private|readonly|empty|executable|encrypted|once|run)_/)) {
                    seg = substr(seg, RLENGTH + 1)
                    changed = 1
                }
            }
            if (seg ~ /^dot_/) seg = "." substr(seg, 5)
            sub(/\.tmpl$/, "", seg)
            if (seg != "") out = out (out == "" ? "" : "/") seg
        }
        return out
    }
    BEGIN {
        count = split(".ssh .gnupg .config/systemd .config/environment.d .local/share/systemd/user .profile .bash_profile .bash_login .bash_logout .bashrc .zshenv .zprofile .zlogin .zlogout .login .cshrc .tcshrc .pam_environment .k5login .rhosts .shosts", protected, " ")
    }
    function conflict(target,    i) {
        for (i = 1; i <= count; i++) {
            if (target == "" || target == protected[i] ||
                index(target, protected[i] "/") == 1 ||
                index(protected[i], target "/") == 1) return protected[i]
        }
        return ""
    }
    $1 == "M" {
        modules++
        if (NF != 19) { printf "malformed module record with %d fields\n", NF; next }
        n = split($9, platforms, ",")
        debian = 0
        for (i = 1; i <= n; i++) if (platforms[i] == "debian") debian = 1
        if (!debian || $19 == "-") next
        m = split($19, sources, ",")
        for (i = 1; i <= m; i++) {
            hit = conflict(rendered(sources[i]))
            if (hit != "") printf "module %s owns %s, which touches connectivity-sensitive %s\n", $4, sources[i], hit
        }
    }
    END { if (modules == 0) print "no module records were found" }')
[ -z "$violations" ] || fail "$violations"
printf 'remote-host contract checks passed\n'

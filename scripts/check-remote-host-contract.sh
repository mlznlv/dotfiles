#!/usr/bin/env bash

# Remote-host contract guard (ADR 0016). It fails closed when a module that
# supports `debian` owns a connectivity-sensitive home target, when platform
# detection reads a hostname, or when the ADR loses its required content or
# leaks private-looking data. The root can be overridden for tests.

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
    '### Initial selection' '### Platforms' '### Headless and remote sessions' \
    '### Connectivity safety' '### Verification' '### Implementation split'; do
    require_text "$ADR" "$text"
done
require_text docs/adr/README.md '[0016](0016-define-remote-development-host-contract.md)'

# The ADR is public: no address literal and no runner host name.
if grep -Eiq '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|ai-runner' "${ROOT}/${ADR}"; then
    fail "${ADR} contains an address literal or a private host name"
fi

# Platform behavior is data, never a host name.
for tree in lib bin; do
    [ -d "${ROOT}/${tree}" ] || continue
    if grep -rEiq 'hostname|uname -n|/etc/hosts' "${ROOT}/${tree}"; then
        fail "${tree}/ reads a host name; platform differences must be data"
    fi
done

# Rendered home targets that are read at login or grant access. A `debian`
# module may own none of them until a superseding ADR accepts them.
check_modules() {
    find "${ROOT}/.chezmoidata/modules" -type f -name '*.toml' -print 2>/dev/null |
        LC_ALL=C sort | while IFS= read -r manifest; do
        awk -v file="$manifest" '
            function rendered(path,    n, parts, i, seg, out, changed) {
                sub(/^home\//, "", path)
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
                    out = out (i > 1 ? "/" : "") seg
                }
                return out
            }
            function protected(target) {
                return target ~ /^\.ssh(\/|$)/ || target ~ /^\.gnupg(\/|$)/ ||
                    target ~ /^\.config\/(systemd|environment\.d)(\/|$)/ ||
                    target ~ /^\.(profile|bash_profile|bash_login|bash_logout|bashrc|zshenv|zprofile|zlogin|pam_environment)$/
            }
            /^platforms[ \t]*=/ && /"debian"/ { debian = 1 }
            /^home\.chezmoi\.sources[ \t]*=/ {
                line = $0
                while (match(line, /"[^"]*"/)) {
                    sources[++count] = substr(line, RSTART + 1, RLENGTH - 2)
                    line = substr(line, RSTART + RLENGTH)
                }
            }
            END {
                if (!debian) exit 0
                for (i = 1; i <= count; i++) {
                    if (protected(rendered(sources[i]))) {
                        printf "%s owns connectivity-sensitive target %s\n", file, rendered(sources[i])
                        bad = 1
                    }
                }
                exit bad
            }' "$manifest" || return 1
    done
}

violations=$(check_modules 2>&1) || fail "${violations}"
printf 'remote-host contract checks passed\n'

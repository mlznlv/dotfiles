#!/usr/bin/env bash

# Portable profile transfer regressions (ADR 0013): exact export bytes, bounded
# private import, input privacy, cleanup, signals, and portability.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd -P)
TEST_PARENT=$(CDPATH= cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
TEST_ROOT=$(mktemp -d "${TEST_PARENT%/}/dotfiles-transfer-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TEST_ROOT"' EXIT

CLI="${PROJECT_ROOT}/bin/dotfiles"
HOME_ROOT="${TEST_ROOT}/home"
SNAPSHOTS="${TEST_ROOT}/snapshots"
PROBE_BIN="${TEST_ROOT}/probe-bin"
PROBE_LOG="${TEST_ROOT}/probe.log"
CHEZMOI_PROBE="${TEST_ROOT}/chezmoi-probe"
REAL_CHEZMOI=$(command -v chezmoi) || exit 1
PYTHON_BIN=$(command -v python3) || exit 1
mkdir -p "$HOME_ROOT" "$PROBE_BIN" "$SNAPSHOTS"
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
export TMPDIR=$SNAPSHOTS

checks=0
failures=0
STATUS=0
OUTPUT=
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
check_same_bytes() { if cmp -s "$2" "$3"; then pass; else fail "$1"; fi; }
check_no_snapshot() { check_equal "$1 leaves no input snapshot" "$(find "$SNAPSHOTS" -mindepth 1)" ''; }
check_private() {
    check_lacks "$1 hides the configuration root" "$TEST_ROOT"
    check_lacks "$1 hides the snapshot name" 'dotfiles-import.'
    check_lacks "$1 does not echo input" private.sentinel
}
mode_of() {
    if stat -f '%Lp' "$1" >/dev/null 2>&1; then stat -f '%Lp' "$1"; else stat -c '%a' "$1"; fi
}
new_root() {
    local root="${TEST_ROOT}/$1"
    mkdir -p "$root"
    chmod 700 "$root"
    printf '%s\n' "$root"
}
body_for() {
    local list=$1
    printf 'schema = 1\n\n[profile]\nmodules = ["%s"]\n' "${list//,/\", \"}"
}
run_cli() {
    local root=$1
    shift
    OUTPUT=$(XDG_CONFIG_HOME="$root" "$CLI" "$@" 2>&1)
    STATUS=$?
}
import_file() {
    local root=$1 name=$2 file=$3
    shift 3
    OUTPUT=$(XDG_CONFIG_HOME="$root" "$CLI" profile import "$name" "$@" < "$file" 2>&1)
    STATUS=$?
}
# Keeps stdout and stderr apart so exact exported bytes stay observable.
export_split() {
    local root=$1
    shift
    XDG_CONFIG_HOME="$root" "$CLI" profile export "$@" \
        > "${TEST_ROOT}/stdout" 2> "${TEST_ROOT}/stderr"
    STATUS=$?
    OUTPUT=$(cat "${TEST_ROOT}/stderr")
}
tree_listing() {
    find "$1" -print | LC_ALL=C sort | while IFS= read -r entry; do
        printf '%s %s ' "$entry" "$(mode_of "$entry")"
        if [ -f "$entry" ]; then cksum < "$entry"; else printf '\n'; fi
    done
}

CURATED=shell.zsh,shell.zsh.autosuggestions,prompt.starship
EXPECTED="${TEST_ROOT}/expected.toml"
body_for "$CURATED" > "$EXPECTED"

# Export writes exactly the canonical bytes and changes nothing.
SOURCE=$(new_root source)
run_cli "$SOURCE" profile save daily --profile shell.minimal --platform debian
check_status 'fixture save succeeds' 0
BEFORE=$(tree_listing "$SOURCE")
for platform in debian macos; do
    export_split "$SOURCE" daily --platform "$platform"
    check_status "export succeeds for $platform" 0
    check_same_bytes "export is byte exact for $platform" "$EXPECTED" "${TEST_ROOT}/stdout"
    check_equal "export is quiet on stderr for $platform" "$OUTPUT" ''
done
check_equal 'export does not mutate' "$(tree_listing "$SOURCE")" "$BEFORE"

export_rejected() {
    export_split "$SOURCE" "$2" --platform debian
    check_status "$1 export" 3
    check_equal "$1 export writes no stdout" "$(wc -c < "${TEST_ROOT}/stdout" | tr -d ' ')" 0
    check_private "$1 export"
}
export_rejected missing absent
body_for private.sentinel > "$SOURCE/dotfiles/profiles/unknown.toml"
printf 'schema = 1\n\n[profile]\nmodules = ["shell.zsh"]' > "$SOURCE/dotfiles/profiles/short.toml"
chmod 600 "$SOURCE/dotfiles/profiles/unknown.toml" "$SOURCE/dotfiles/profiles/short.toml"
export_rejected incompatible unknown
export_rejected noncanonical short

# A separate child with closed stdout: the write fails and emits nothing.
# Truly closed descriptors need Bash invoked directly: some env launchers (uutils)
# reopen closed fds 0 and 1 before the shebang's Bash starts.
{ XDG_CONFIG_HOME="$SOURCE" "$BASH" "$CLI" profile export daily --platform debian >&- 2> "${TEST_ROOT}/stderr"; } \
    > "${TEST_ROOT}/stdout"
STATUS=$?
OUTPUT=$(cat "${TEST_ROOT}/stderr")
check_status 'closed stdout fails export' 4
check_equal 'closed stdout receives zero bytes' "$(wc -c < "${TEST_ROOT}/stdout" | tr -d ' ')" 0
check_contains 'closed stdout is reported' 'export could not be written'
check_lacks 'closed stdout hides source paths' "$PROJECT_ROOT"

# Through the real entry point: launchers leave a read-only stdout as it is.
: > "${TEST_ROOT}/read-only.output"
BEFORE=$(tree_listing "$SOURCE")
XDG_CONFIG_HOME="$SOURCE" "$CLI" profile export daily --platform debian \
    1< "${TEST_ROOT}/read-only.output" 2> "${TEST_ROOT}/stderr"
STATUS=$?
OUTPUT=$(cat "${TEST_ROOT}/stderr")
check_status 'read-only stdout fails export' 4
check_equal 'read-only stdout receives zero bytes' "$(wc -c < "${TEST_ROOT}/read-only.output" | tr -d ' ')" 0
check_contains 'read-only stdout is reported' 'export could not be written'
check_lacks 'read-only stdout hides source paths' "$PROJECT_ROOT"
check_equal 'read-only stdout changes no profile' "$(tree_listing "$SOURCE")" "$BEFORE"

# Redirect, pipe, and fragmented pipe all keep the exact bytes.
TARGET=$(new_root target)
import_file "$TARGET" redirected "$EXPECTED" --platform macos
check_status 'redirect import succeeds' 0
check_equal 'import reports creation without selecting' "$OUTPUT" 'Saved profile created: redirected
Local selection: unchanged.
Managed home configuration: unchanged.'
check_same_bytes 'redirect import is byte exact' "$EXPECTED" "$TARGET/dotfiles/profiles/redirected.toml"
check_equal 'imported file mode' "$(mode_of "$TARGET/dotfiles/profiles/redirected.toml")" 600
check_absent 'import never selects' "$TARGET/dotfiles/active-selection.toml"
check_no_snapshot 'successful import'
OUTPUT=$(cat "$EXPECTED" | XDG_CONFIG_HOME="$TARGET" "$CLI" profile import piped 2>&1)
STATUS=$?
check_status 'pipe import succeeds' 0
check_same_bytes 'pipe import is byte exact' "$EXPECTED" "$TARGET/dotfiles/profiles/piped.toml"
OUTPUT=$({ head -c 7 "$EXPECTED"; sleep 0.3; tail -c +8 "$EXPECTED" | head -c 20; sleep 0.3
    tail -c +28 "$EXPECTED"; } | XDG_CONFIG_HOME="$TARGET" "$CLI" profile import fragmented 2>&1)
STATUS=$?
check_status 'fragmented pipe import succeeds' 0
check_same_bytes 'short reads are not EOF' "$EXPECTED" "$TARGET/dotfiles/profiles/fragmented.toml"
import_file "$TARGET" piped "$EXPECTED"
check_status 'identical import succeeds' 0
check_contains 'identical import is unchanged' 'Saved profile unchanged: piped'
body_for prompt.starship > "${TEST_ROOT}/other.toml"
import_file "$TARGET" piped "${TEST_ROOT}/other.toml"
check_status 'different import collides' 3
check_same_bytes 'collision preserves bytes' "$EXPECTED" "$TARGET/dotfiles/profiles/piped.toml"
check_no_snapshot 'collision'

# Rejected input publishes nothing and is never echoed.
rejected() {
    local label=$1 file=$2 status=$3 message=$4 root
    root=$(new_root "reject-${label// /-}")
    import_file "$root" daily "$file" --platform debian
    check_status "$label" "$status"
    check_contains "$label diagnostic" "$message"
    check_absent "$label leaves storage untouched" "$root/dotfiles"
    check_no_snapshot "$label"
    check_private "$label"
}
rejected_bytes() {
    printf "$2" > "${TEST_ROOT}/input"
    rejected "$1" "${TEST_ROOT}/input" 3 "$3"
}
HEAD_BYTES='schema = 1\n\n[profile]\n'
LINE='modules = ["private.sentinel"]'
rejected_bytes 'empty input' '' 'is invalid'
rejected_bytes 'missing newline' "${HEAD_BYTES}${LINE}" 'is invalid'
rejected_bytes 'extra newline' "${HEAD_BYTES}${LINE}\n\n" 'is invalid'
rejected_bytes 'trailing NUL' "${HEAD_BYTES}${LINE}\n\0" 'is invalid'
rejected_bytes 'NUL for newline' "${HEAD_BYTES}${LINE}\0" 'is invalid'
rejected_bytes 'carriage returns' 'schema = 1\r\n\r\n[profile]\r\nmodules = ["private.sentinel"]\r\n' 'is invalid'
rejected_bytes 'command substitution' "${HEAD_BYTES}modules = [\"\$(touch private.sentinel)\"]\n" 'is invalid'
rejected_bytes 'template text' '{{ output "private.sentinel" }}\n' 'is invalid'
rejected_bytes 'future schema' 'schema = 2\nprivate.sentinel\n' 'unsupported saved profile schema'
rejected_bytes 'unknown module' "${HEAD_BYTES}${LINE}\n" 'not a valid composition for debian'
head -c 16384 /dev/zero | tr '\0' x > "${TEST_ROOT}/input"
rejected 'input at the limit' "${TEST_ROOT}/input" 3 'is invalid'
printf x >> "${TEST_ROOT}/input"
rejected 'limit plus one' "${TEST_ROOT}/input" 3 'exceeds 16384 bytes'
head -c 1048576 /dev/zero > "${TEST_ROOT}/input"
rejected 'oversized input' "${TEST_ROOT}/input" 3 'exceeds 16384 bytes'

# Read and snapshot failures are status 4.
mkdir "${TEST_ROOT}/directory-input"
rejected 'directory on stdin' "${TEST_ROOT}/directory-input" 4 'could not be read'
ROOT=$(new_root write-only)
OUTPUT=$(XDG_CONFIG_HOME="$ROOT" "$CLI" profile import daily 0> "${TEST_ROOT}/write-only.input" 2>&1)
STATUS=$?
check_status 'write-only stdin' 4
check_absent 'write-only stdin publishes nothing' "$ROOT/dotfiles"
check_no_snapshot 'write-only stdin'
ROOT=$(new_root no-temp)
OUTPUT=$(TMPDIR="${TEST_ROOT}/private.sentinel" XDG_CONFIG_HOME="$ROOT" "$CLI" profile import daily < "$EXPECTED" 2>&1)
STATUS=$?
check_status 'missing temporary directory' 4
check_absent 'missing temporary directory publishes nothing' "$ROOT/dotfiles"
check_private 'missing temporary directory'
BEFORE=$(tree_listing "$TARGET")
OUTPUT=$(TMPDIR="$TARGET/dotfiles/profiles" XDG_CONFIG_HOME="$TARGET" "$CLI" profile import daily < "$EXPECTED" 2>&1)
STATUS=$?
check_status 'snapshot inside the profile store is refused' 4
check_equal 'profile store receives no snapshot' "$(tree_listing "$TARGET")" "$BEFORE"

# A signal sent only to the CLI stops a blocked read while the producer stays
# open. The driver writes seven bytes, signals, and bounds the wait; a surviving
# reader would still accept bytes after the CLI exits.
cat > "${TEST_ROOT}/signal-driver.py" <<'EOF'
import glob, os, signal, stat, subprocess, sys, time

name, log, command = sys.argv[1], sys.argv[2], sys.argv[3:]
number = getattr(signal, "SIG" + name)
ignored = os.environ.get("IGNORED_SIGNAL")

def prepare():
    signal.signal(number, signal.SIG_DFL)
    if ignored:
        signal.signal(getattr(signal, "SIG" + ignored), signal.SIG_IGN)

with open(log, "wb") as output:
    process = subprocess.Popen(
        command, stdin=subprocess.PIPE, stdout=output, stderr=output, bufsize=0,
        start_new_session=True, preexec_fn=prepare)
try:
    process.stdin.write(b"schema ")
    pattern = os.path.join(os.environ["TMPDIR"], "dotfiles-import.*")
    deadline = time.monotonic() + 10
    found = []
    while time.monotonic() < deadline:
        found = glob.glob(pattern)
        if found and os.path.getsize(found[0]) == 7:
            break
        time.sleep(0.01)
    else:
        sys.exit("snapshot never received the input")
    mode = stat.S_IMODE(os.stat(found[0]).st_mode)
    process.send_signal(number)
    try:
        status = process.wait(timeout=10)
    except subprocess.TimeoutExpired:
        status = "blocked"
    reader = "gone"
    if status != "blocked":
        try:
            process.stdin.write(b"x")
            reader = "alive"
        except BrokenPipeError:
            pass
    print("status=%s mode=%o reader=%s" % (status, mode, reader))
finally:
    try:
        os.killpg(process.pid, signal.SIGKILL)
    except (ProcessLookupError, PermissionError):
        pass
EOF
# Each case is signal:status:inherited-ignored-signal.
for case_spec in HUP:129: INT:130: TERM:143: HUP:129:TERM; do
    IFS=: read -r name expected ignored <<< "$case_spec"
    label="$name${ignored:+ with ignored $ignored}"
    ROOT=$(new_root "signal-$name-$ignored")
    OUTPUT=$(IGNORED_SIGNAL="$ignored" XDG_CONFIG_HOME="$ROOT" "$PYTHON_BIN" -I \
        "${TEST_ROOT}/signal-driver.py" "$name" "${TEST_ROOT}/signal.out" "$CLI" profile import daily 2>&1)
    STATUS=$?
    check_equal "$label stops a blocked read" "$OUTPUT" "status=$expected mode=600 reader=gone"
    check_equal "$label is silent" "$(cat "${TEST_ROOT}/signal.out")" ''
    check_absent "$label publishes nothing" "$ROOT/dotfiles"
    check_no_snapshot "$label"
    rm -f "$SNAPSHOTS"/dotfiles-import.*
done

# A closed stdin cannot start the reader.
ROOT=$(new_root closed-stdin)
OUTPUT=$(XDG_CONFIG_HOME="$ROOT" "$BASH" "$CLI" profile import daily <&- 2>&1)
STATUS=$?
check_status 'closed stdin' 4
check_equal 'closed stdin diagnostic' "$OUTPUT" 'error: saved profile input could not be read'
check_absent 'closed stdin publishes nothing' "$ROOT/dotfiles"
check_no_snapshot 'closed stdin'

# A terminal on stdin is a usage error that reads and writes nothing.
ROOT=$(new_root terminal)
OUTPUT=$(XDG_CONFIG_HOME="$ROOT" "$PYTHON_BIN" -I -c '
import os, subprocess, sys
master, slave = os.openpty()
result = subprocess.run(sys.argv[1:], stdin=slave, capture_output=True, timeout=30)
sys.stdout.buffer.write(result.stdout + result.stderr)
sys.exit(result.returncode)
' "$CLI" profile import daily 2>&1)
STATUS=$?
check_status 'terminal stdin' 2
check_contains 'terminal stdin shows a redirection hint' 'dotfiles profile import daily < '
check_absent 'terminal stdin creates nothing' "$ROOT/dotfiles"

# Syntax, platform, and unsafe storage.
ROOT=$(new_root syntax)
for args in 'export' 'export Bad' 'export ok extra' 'export ok --force' 'export ok --platform' \
    'export ok --platform debian --platform debian' 'import' 'import Bad' 'import ../x' \
    'import ok file.toml' 'import ok --force' 'import ok --platform' \
    'import ok --platform debian --platform debian'; do
    # shellcheck disable=SC2086
    run_cli "$ROOT" profile $args
    check_status "syntax rejected: $args" 2
done
for command in export import; do
    run_cli "$ROOT" profile "$command" ok --platform windows
    check_status "$command unsupported platform" 3
    run_cli "$ROOT" module "$command" ok
    check_status "module has no $command subcommand" 2
    run_cli "$ROOT" profile "$command" --help
    check_status "$command help" 0
done
check_absent 'syntax failures create nothing' "$ROOT/dotfiles"
mkdir -p "$ROOT/dotfiles" "${TEST_ROOT}/elsewhere"
chmod 700 "$ROOT/dotfiles" "${TEST_ROOT}/elsewhere"
ln -s "${TEST_ROOT}/elsewhere" "$ROOT/dotfiles/profiles"
import_file "$ROOT" daily "$EXPECTED"
check_status 'symlinked profile store is refused' 3
check_equal 'symlinked store receives nothing' "$(find "${TEST_ROOT}/elsewhere" -mindepth 1)" ''
check_no_snapshot 'unsafe store'
import_file "${PROJECT_ROOT}/inside" daily "$EXPECTED"
check_status 'storage inside the repository is refused' 3
check_absent 'repository stays untouched' "${PROJECT_ROOT}/inside"

# Drift: compatible input keeps its bytes; incompatible platforms are refused.
DRIFT="${TEST_ROOT}/drift"
mkdir "$DRIFT"
cp -R "${PROJECT_ROOT}/.chezmoidata" "${PROJECT_ROOT}/home" "${PROJECT_ROOT}/docs" "$DRIFT/"
sed -e 's/^platforms = .*/platforms = ["macos"]/' -e '/^prerequisites\.debian\./d' \
    "${PROJECT_ROOT}/.chezmoidata/modules/prompt/starship.toml" \
    > "$DRIFT/.chezmoidata/modules/prompt/starship.toml"
sed 's/^platforms = .*/platforms = ["macos"]/' "${PROJECT_ROOT}/.chezmoidata/profiles/shell/minimal.toml" \
    > "$DRIFT/.chezmoidata/profiles/shell/minimal.toml"
ROOT=$(new_root drift-root)
export DOTFILES_SOURCE_DIR=$DRIFT
run_cli "$ROOT" catalog validate
check_status 'drift fixture is a valid catalog' 0
import_file "$ROOT" mac "$EXPECTED" --platform macos
check_status 'compatible drift imports' 0
check_same_bytes 'compatible drift keeps bytes' "$EXPECTED" "$ROOT/dotfiles/profiles/mac.toml"
import_file "$ROOT" linux "$EXPECTED" --platform debian
check_status 'incompatible platform import' 3
check_contains 'incompatible platform diagnostic' 'not a valid composition for debian'
check_absent 'incompatible platform publishes nothing' "$ROOT/dotfiles/profiles/linux.toml"
export_split "$ROOT" mac --platform debian
check_status 'incompatible platform export' 3
check_equal 'incompatible export writes no stdout' "$(wc -c < "${TEST_ROOT}/stdout" | tr -d ' ')" 0
unset DOTFILES_SOURCE_DIR
check_no_snapshot 'drift'

# A missing Chezmoi is reported as unavailable, not as an invalid composition.
UNAVAILABLE='error: saved profile composition could not be checked because Chezmoi or the catalog is unavailable'
ROOT=$(new_root no-chezmoi)
export DOTFILES_CHEZMOI_BIN="${TEST_ROOT}/private.sentinel-chezmoi"
export_split "$SOURCE" daily --platform debian
check_status 'export without Chezmoi' 4
check_equal 'export without Chezmoi writes no stdout' "$(wc -c < "${TEST_ROOT}/stdout" | tr -d ' ')" 0
check_equal 'export without Chezmoi diagnostic' "$OUTPUT" "$UNAVAILABLE"
check_private 'export without Chezmoi'
XDG_CONFIG_HOME="$ROOT" "$CLI" profile import daily --platform debian \
    < "$EXPECTED" > "${TEST_ROOT}/stdout" 2> "${TEST_ROOT}/stderr"
STATUS=$?
OUTPUT=$(cat "${TEST_ROOT}/stderr")
check_status 'import without Chezmoi' 4
check_equal 'import without Chezmoi writes no stdout' "$(wc -c < "${TEST_ROOT}/stdout" | tr -d ' ')" 0
check_equal 'import without Chezmoi diagnostic' "$OUTPUT" "$UNAVAILABLE"
check_private 'import without Chezmoi'
check_absent 'import without Chezmoi publishes nothing' "$ROOT/dotfiles"
check_no_snapshot 'import without Chezmoi'
export DOTFILES_CHEZMOI_BIN=$CHEZMOI_PROBE

OUTPUT=$(cat "$PROBE_LOG")
check_equal 'no provider, network, editor, or apply call occurs' "$OUTPUT" ''
check_equal 'managed HOME stays untouched' "$(find "$HOME_ROOT" -mindepth 1)" ''

printf '%s saved-profile-transfer checks, %s failures\n' "$checks" "$failures"
[ "$failures" -eq 0 ]

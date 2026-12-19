#!/usr/bin/env bash
# Exercise the wrapper with simulator-style output; no HDL tools required.
set -eu
check="$(dirname "$0")/run_check.sh"
failures=0
expect() {
    local expected="$1" label="$2" output="$3" child_status="${4:-0}"
    local actual=0
    "$check" bash -c 'printf "%s" "$1"; exit "$2"' _ "$output" "$child_status" >/dev/null 2>&1 || actual=$?
    if [ "$actual" != "$expected" ]; then
        printf '%s: expected %s, got %s\n' "$label" "$expected" "$actual" >&2
        failures=$((failures+1))
    fi
}
expect 0 normal $'shape 8x8\n    RESULT: PASS\nsimulator finished\n'
expect 0 crlf $'\tRESULT: PASS\r\n'
expect 1 absent 'simulation interrupted'
expect 1 fail_only '    RESULT: FAIL (timeout)'
expect 1 child_failure '    RESULT: PASS' 7
expect 1 logged_literal 'diagnostic: expected RESULT: PASS'
expect 1 extra_text '    RESULT: PASS (precheck only)'
expect 1 contradiction $'    RESULT: PASS\n    RESULT: FAIL (timeout)\n'
expect 1 contradiction_reversed $'    RESULT: FAIL (timeout)\n    RESULT: PASS\n'
expect 1 duplicate $'    RESULT: PASS\n    RESULT: PASS\n'
expect 1 unknown_verdict $'    RESULT: PENDING\n    RESULT: PASS\n'
[ "$failures" -eq 0 ]
printf '11 simulator-verdict checks passed\n'

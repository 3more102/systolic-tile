#!/usr/bin/env bash
# Run a simulation and turn its self-check verdict into an exit code.
#
# Icarus exits 0 even when a testbench reports failures, so the verdict has to
# come from the output. Require exactly one verdict line and an exact PASS;
# incidental mentions, missing verdicts, and conflicting verdicts do not pass.
#
# Usage: run_check.sh <command> [args...]
set -u

out=$("$@" 2>&1)
status=$?
printf '%s\n' "$out"

if [ $status -ne 0 ]; then
    echo "*** FAILED (exit $status): $*" >&2
    exit 1
fi

if printf '%s\n' "$out" | LC_ALL=C awk '
    /^[[:space:]]*RESULT:/ { total++ }
    /^[[:space:]]*RESULT: PASS[[:space:]]*$/ { passed++ }
    END { exit !(total == 1 && passed == 1) }
'; then
    exit 0
fi

echo "*** FAILED (expected exactly one PASS verdict): $*" >&2
exit 1

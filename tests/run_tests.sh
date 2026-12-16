#!/usr/bin/env bash

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$TEST_DIR")"
FAILED_SUITES=0

run_suite() {
    echo
    echo "==== $1 ===="
    shift
    if ! "$@"; then
        FAILED_SUITES=$(( FAILED_SUITES + 1 ))
    fi
}

run_suite "Bash syntax check" bash -c 'for f in "$@"; do bash -n "$f" || exit 1; done' _ \
    "$PROJECT_DIR/oslab.sh" "$PROJECT_DIR"/scripts/*.sh "$TEST_DIR"/*.sh
run_suite "Algorithm unit tests" bash "$TEST_DIR/test_algorithms.sh"
run_suite "Command-line input tests" bash "$TEST_DIR/test_cli.sh"
run_suite "System monitor tests" bash "$TEST_DIR/test_monitor.sh"
run_suite "Main menu integration tests" bash "$TEST_DIR/test_integration.sh"

echo
if [ "$FAILED_SUITES" -eq 0 ]; then
    echo "ALL TEST SUITES PASSED"
else
    echo "$FAILED_SUITES TEST SUITE(S) FAILED"
fi
[ "$FAILED_SUITES" -eq 0 ]

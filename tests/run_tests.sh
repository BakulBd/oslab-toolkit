#!/usr/bin/env bash
# Runs every test suite. Use: make test

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$TEST_DIR")"
FAILED_SUITES=0

run_suite() {
    echo
    echo "################ $1 ################"
    shift
    if ! "$@"; then
        FAILED_SUITES=$(( FAILED_SUITES + 1 ))
    fi
}

for program in scheduler paging test_algorithms; do
    if [ ! -x "$PROJECT_DIR/bin/$program" ]; then
        echo "bin/$program is missing. Run 'make test' instead of running this script directly."
        exit 1
    fi
done

run_suite "Bash syntax check" bash -n "$PROJECT_DIR/oslab.sh" "$PROJECT_DIR"/scripts/*.sh
run_suite "Algorithm unit tests (C)" "$PROJECT_DIR/bin/test_algorithms"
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

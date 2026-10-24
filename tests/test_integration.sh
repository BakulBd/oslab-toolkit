#!/usr/bin/env bash
# Checks that the main menu starts each module and returns correctly.

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$TEST_DIR")"
source "$TEST_DIR/test_helpers.sh"

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

menu() {
    printf '%b' "$1" | bash "$PROJECT_DIR/oslab.sh" 2>&1
}

output=$(menu "0\n")
check_contains "exit option says goodbye" "Goodbye." "$output"

output=$(menu "")
check_contains "empty input exits main menu" "Goodbye." "$output"

output=$(menu "7\nhello\n0\n")
check_equal "invalid main menu choices rejected" "2" "$(grep -c 'Invalid input' <<< "$output")"

output=$(menu "1\n2\n0\n0\n")
check_contains "monitor opens from main menu" "Linux System Monitor (real data" "$output"
check_contains "monitor shows memory" "Total RAM" "$output"
check_contains "back from monitor to main menu" "Goodbye." "$output"

output=$(menu "2\n1\n2\nP1 0 3\nP2 1 2\n0\n0\n")
check_contains "scheduler opens from main menu" "Simulation only: this does not change the real Linux scheduler." "$output"
check_contains "scheduler result through main menu" "Average waiting time:    1.00" "$output"

output=$(menu "3\n2\n1 2 1 3\n2\n0\n0\n")
check_contains "paging opens from main menu" "Page Replacement Simulator" "$output"
check_contains "paging result through main menu" "Page faults:      3" "$output"

mkdir -p "$WORK_DIR/copy"
cp -r "$PROJECT_DIR/oslab.sh" "$PROJECT_DIR/scripts" "$WORK_DIR/copy/"
output=$(printf '2\n0\n' | bash "$WORK_DIR/copy/oslab.sh")
check_contains "missing program gives a helpful message" "'scheduler' is not built yet. Run 'make'" "$output"

finish_tests "Main menu integration tests"

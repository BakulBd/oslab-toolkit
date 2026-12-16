#!/usr/bin/env bash

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS="$TEST_DIR/../scripts"
INPUTS="$TEST_DIR/inputs"
source "$TEST_DIR/test_helpers.sh"

run_with_input() {
    OUTPUT=$(printf '%b' "$2" | bash "$SCRIPTS/$1.sh" 2>&1)
    STATUS=$?
}

echo "== Scheduler: results from sample input files =="
OUTPUT=$(bash "$SCRIPTS/scheduler.sh" < "$INPUTS/sched_textbook.txt")
check_contains "textbook FCFS averages" "FCFS                                   8.75          4.75" "$OUTPUT"
check_contains "textbook SJF averages" "SJF (non-preemptive)                   8.00          4.00" "$OUTPUT"
check_contains "textbook SRTF averages" "SRTF (preemptive SJF)                  7.00          3.00" "$OUTPUT"
check_contains "textbook priority averages" "Priority (non-preemptive)              9.50          5.50" "$OUTPUT"
check_contains "textbook round robin averages" "Round Robin (q=2)                      9.00          5.00" "$OUTPUT"
check_contains "priority column shown" "Process   Arrival  Burst  Priority  Completion  Turnaround  Waiting" "$OUTPUT"
check_contains "textbook SJF Gantt order" "| P1     | P3     | P2     | P4     |" "$OUTPUT"
OUTPUT=$(bash "$SCRIPTS/scheduler.sh" < "$INPUTS/sched_idle.txt")
check_contains "idle periods shown in Gantt chart" "| IDLE   | P1     | IDLE   | P2     | P3     | P4     |" "$OUTPUT"
check_contains "idle Gantt time labels" "0        2        5        10       12       16       17" "$OUTPUT"

echo "== Scheduler: invalid and empty input =="
run_with_input scheduler ""
check_equal "empty input exits normally" "0" "$STATUS"

run_with_input scheduler "9\nx\n0\n"
check_contains "menu choice 9 rejected" "Invalid input. Enter a whole number from 0 to 6." "$OUTPUT"

run_with_input scheduler "1\n0\n21\nabc\n1\nP1 0 5\n0\n"
check_equal "bad process counts rejected 3 times" "3" "$(grep -o 'Invalid input' <<< "$OUTPUT" | wc -l)"
check_contains "valid input accepted after errors" "Average waiting time:    0.00" "$OUTPUT"

bad_lines="P1 0\nP1 0 0\nP1 -1 5\nP1 0 5 9\nP1234567 0 5\nP1 0 abc\nP@ 0 5\nP1 0 1001\n"
run_with_input scheduler "1\n1\n${bad_lines}P1 0 5\n0\n"
check_equal "8 bad process lines rejected" "8" "$(grep -o 'Invalid. Example' <<< "$OUTPUT" | wc -l)"

run_with_input scheduler "1\n2\nP1 0 5\nP1 1 2\nP2 1 2\n0\n"
check_contains "duplicate process ID rejected" "Process ID 'P1' is already used" "$OUTPUT"

run_with_input scheduler "4\n1\nP1 0 5\nP1 0 5 100\nP1 0 5 x\nP1 0 5 3\n0\n"
check_equal "priority needs a fourth number from 0 to 99" "3" "$(grep -o 'Invalid. Example: P1 0 5 2' <<< "$OUTPUT" | wc -l)"
check_contains "priority run finishes" "Average waiting time:    0.00" "$OUTPUT"

run_with_input scheduler "5\n2\nP1 0 6\nP2 0 6\n0\n101\n1\n0\n"
check_equal "quantum 0 and 101 rejected" "2" "$(grep -c 'from 1 to 100' <<< "$OUTPUT")"
check_contains "long Gantt chart wraps after 10 blocks" "10       11       12" "$OUTPUT"
check_contains "round robin q=1 result" "Average waiting time:    5.50" "$OUTPUT"

run_with_input scheduler "1\n3\nP1 0 5\n"
check_equal "input ending halfway exits normally" "0" "$STATUS"

long_line=$(printf 'A%.0s' {1..300})
run_with_input scheduler "1\n1\n${long_line}\nP1 0 5\n0\n"
check_contains "very long line rejected" "Input line is too long." "$OUTPUT"
check_contains "program continues after long line" "Average turnaround time: 5.00" "$OUTPUT"

echo "== Paging: results from sample input files =="
OUTPUT=$(bash "$SCRIPTS/paging.sh" < "$INPUTS/paging_textbook.txt")
check_contains "textbook FIFO totals" "FIFO (First In, First Out)        5       15" "$OUTPUT"
check_contains "textbook Optimal totals" "Optimal (farthest next use)      11        9" "$OUTPUT"
check_contains "textbook LRU totals" "LRU (Least Recently Used)         8       12" "$OUTPUT"
check_contains "step 4 shows replaced page 7" "4     2     | 2   0   1   | FAULT  7" "$OUTPUT"
OUTPUT=$(bash "$SCRIPTS/paging.sh" < "$INPUTS/paging_belady.txt")
check_contains "Belady FIFO 3 frames: 9 faults" "FIFO (First In, First Out)        3        9" "$OUTPUT"
check_contains "Belady FIFO 4 frames: 10 faults" "FIFO (First In, First Out)        2       10" "$OUTPUT"
OUTPUT=$(bash "$SCRIPTS/paging.sh" < "$INPUTS/paging_repeated.txt")
check_contains "comma-separated input accepted" "Total references: 7" "$OUTPUT"
check_contains "repeated pages FIFO: 3 hits, 4 faults" "FIFO (First In, First Out)        3        4" "$OUTPUT"
check_contains "repeated pages LRU: 4 hits, 3 faults" "LRU (Least Recently Used)         4        3" "$OUTPUT"

echo "== Paging: invalid and empty input =="
run_with_input paging ""
check_equal "empty input exits normally" "0" "$STATUS"

run_with_input paging "5\n1\n\n1 2 x\n1 -2 3\n1 100\n1 2 3\n0\n11\n3\n0\n"
check_contains "menu choice 5 rejected" "Invalid input. Enter a whole number from 0 to 4." "$OUTPUT"
check_contains "empty reference string rejected" "The reference string is empty." "$OUTPUT"
check_contains "letter in reference string rejected" "'x' is not a page number from 0 to 99." "$OUTPUT"
check_contains "negative page rejected" "'-2' is not a page number from 0 to 99." "$OUTPUT"
check_contains "page above 99 rejected" "'100' is not a page number from 0 to 99." "$OUTPUT"
check_equal "frame counts 0 and 11 rejected" "2" "$(grep -c 'from 1 to 10' <<< "$OUTPUT")"
check_contains "valid input accepted after errors" "Page faults:      3" "$OUTPUT"

too_many=$(printf '1 %.0s' {1..51})
run_with_input paging "1\n${too_many}\n1 2\n1\n0\n"
check_contains "more than 50 pages rejected" "Too many pages. The maximum is 50." "$OUTPUT"

run_with_input paging "2\n1 2 3\n"
check_equal "input ending before frame count exits normally" "0" "$STATUS"

finish_tests "Command-line input tests"

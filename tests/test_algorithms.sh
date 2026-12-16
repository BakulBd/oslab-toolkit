#!/usr/bin/env bash

export LC_ALL=C
TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$TEST_DIR/test_helpers.sh"
source "$TEST_DIR/../scripts/common.sh"
source "$TEST_DIR/../scripts/scheduling_lib.sh"
source "$TEST_DIR/../scripts/paging_lib.sh"

set_processes() {
    local i=0

    P_ID=() P_AT=() P_BT=() P_PR=()
    while (( $# )); do
        P_ID[i]=$1 P_AT[i]=$2 P_BT[i]=$3 P_PR[i]=$4
        shift 4
        (( i++ ))
    done
    N=$i
}

gantt_text() {
    local i out=""

    for (( i = 0; i < ${#G_ID[@]}; i++ )); do
        out+="${out:+ }${G_ID[i]}:${G_START[i]}-${G_END[i]}"
    done
    echo "$out"
}

check_schedule() {
    local name=$1 algorithm=$2 gantt=$3 avg_tat=$4 avg_wt=$5 i label
    local -a ct=($6) tat=($7) wt=($8)

    run_schedule "$N" "$algorithm"
    label="$name $(algorithm_name "$algorithm")"
    check_equal "$label gantt" "$gantt" "$(gantt_text)"
    for (( i = 0; i < N; i++ )); do
        check_equal "$label ${P_ID[i]} completion" "${ct[i]}" "${P_CT[i]}"
        check_equal "$label ${P_ID[i]} turnaround" "${tat[i]}" "${P_TAT[i]}"
        check_equal "$label ${P_ID[i]} waiting" "${wt[i]}" "${P_WT[i]}"
    done
    compute_averages "$N"
    check_equal "$label average turnaround" "$avg_tat" "$AVG_TAT"
    check_equal "$label average waiting" "$avg_wt" "$AVG_WT"
}

echo "== Scheduling: all processes arrive at 0 =="
set_processes P1 0 24 3 P2 0 3 1 P3 0 3 2
QUANTUM=4
check_schedule S1 "$FCFS" "P1:0-24 P2:24-27 P3:27-30" 27.00 17.00 "24 27 30" "24 27 30" "0 24 27"
check_schedule S1 "$SJF" "P2:0-3 P3:3-6 P1:6-30" 13.00 3.00 "30 3 6" "30 3 6" "6 0 3"
check_schedule S1 "$SRTF" "P2:0-3 P3:3-6 P1:6-30" 13.00 3.00 "30 3 6" "30 3 6" "6 0 3"
check_schedule S1 "$PRIORITY" "P2:0-3 P3:3-6 P1:6-30" 13.00 3.00 "30 3 6" "30 3 6" "6 0 3"
check_schedule S1 "$RR" "P1:0-4 P2:4-7 P3:7-10 P1:10-30" 15.67 5.67 "30 7 10" "30 7 10" "6 4 7"

echo "== Scheduling: different arrival times =="
set_processes P1 0 7 3 P2 2 4 1 P3 4 1 4 P4 5 4 2
QUANTUM=2
check_schedule S2 "$FCFS" "P1:0-7 P2:7-11 P3:11-12 P4:12-16" 8.75 4.75 "7 11 12 16" "7 9 8 11" "0 5 7 7"
check_schedule S2 "$SJF" "P1:0-7 P3:7-8 P2:8-12 P4:12-16" 8.00 4.00 "7 12 8 16" "7 10 4 11" "0 6 3 7"
check_schedule S2 "$SRTF" "P1:0-2 P2:2-4 P3:4-5 P2:5-7 P4:7-11 P1:11-16" 7.00 3.00 "16 7 5 11" "16 5 1 6" "9 1 0 2"
check_schedule S2 "$PRIORITY" "P1:0-7 P2:7-11 P4:11-15 P3:15-16" 9.50 5.50 "7 11 16 15" "7 9 12 10" "0 5 11 6"
check_schedule S2 "$RR" "P1:0-2 P2:2-4 P1:4-6 P3:6-7 P2:7-9 P4:9-11 P1:11-13 P4:13-15 P1:15-16" 9.00 5.00 "16 9 7 15" "16 7 3 10" "9 3 2 6"
check_schedule "S2 rerun" "$FCFS" "P1:0-7 P2:7-11 P3:11-12 P4:12-16" 8.75 4.75 "7 11 12 16" "7 9 8 11" "0 5 7 7"

echo "== Scheduling: idle CPU =="
set_processes P1 2 3 2 P2 10 2 1 P3 11 4 1 P4 11 1 3
QUANTUM=2
check_schedule S3 "$FCFS" "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P3:12-16 P4:16-17" 4.00 1.50 "5 12 16 17" "3 2 5 6" "0 0 1 5"
check_schedule S3 "$SJF" "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P4:12-13 P3:13-17" 3.25 0.75 "5 12 17 13" "3 2 6 2" "0 0 2 1"
check_schedule S3 "$SRTF" "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P4:12-13 P3:13-17" 3.25 0.75 "5 12 17 13" "3 2 6 2" "0 0 2 1"
check_schedule S3 "$PRIORITY" "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P3:12-16 P4:16-17" 4.00 1.50 "5 12 16 17" "3 2 5 6" "0 0 1 5"
check_schedule S3 "$RR" "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P3:12-14 P4:14-15 P3:15-17" 3.75 1.25 "5 12 17 15" "3 2 6 4" "0 0 2 3"

echo "== Scheduling: equal bursts entered out of order =="
set_processes P3 2 3 1 P1 0 3 2 P2 1 3 3
QUANTUM=1
check_schedule S4 "$FCFS" "P1:0-3 P2:3-6 P3:6-9" 5.00 2.00 "9 3 6" "7 3 5" "4 0 2"
check_schedule S4 "$SJF" "P1:0-3 P2:3-6 P3:6-9" 5.00 2.00 "9 3 6" "7 3 5" "4 0 2"
check_schedule S4 "$SRTF" "P1:0-3 P2:3-6 P3:6-9" 5.00 2.00 "9 3 6" "7 3 5" "4 0 2"
check_schedule S4 "$PRIORITY" "P1:0-3 P3:3-6 P2:6-9" 5.00 2.00 "6 3 9" "4 3 8" "1 0 5"
check_schedule S4 "$RR" "P1:0-1 P2:1-2 P1:2-3 P3:3-4 P2:4-5 P1:5-6 P3:6-7 P2:7-8 P3:8-9" 6.67 3.67 "9 6 8" "7 6 7" "4 3 4"

echo "== Scheduling: single late process =="
set_processes P1 5 3 0
for algorithm in "$FCFS" "$SJF" "$SRTF" "$PRIORITY" "$RR"; do
    check_schedule S5 "$algorithm" "IDLE:0-5 P1:5-8" 3.00 0.00 "8" "3" "0"
done

echo "== Scheduling: preemption details =="
set_processes P1 0 5 0 P2 1 10 0
check_schedule S6 "$SRTF" "P1:0-5 P2:5-15" 9.50 2.00 "5 15" "5 14" "0 4"
set_processes P1 0 8 0 P2 1 2 0
check_schedule S7 "$SRTF" "P1:0-1 P2:1-3 P1:3-10" 6.00 1.00 "10 3" "10 2" "2 0"
set_processes P1 0 6 0 P2 0 6 0
QUANTUM=1
run_schedule "$N" "$RR"
check_equal "S8 RR q=1 keeps 12 separate blocks" 12 "${#G_ID[@]}"
QUANTUM=10
check_schedule S9 "$RR" "P1:0-6 P2:6-12" 9.00 3.00 "6 12" "6 12" "0 6"

frames_text() {
    local -a row
    local f out=""

    read -ra row <<< "${STEP_FRAMES[$1]}"
    for f in "${row[@]}"; do
        (( f == EMPTY )) && f=-
        out+="${out:+ }$f"
    done
    echo "$out"
}

check_paging() {
    local name=$1 refs=$2 frames=$3 algorithm=$4 hits=$5 faults=$6 label

    read -ra REFS <<< "$refs"
    FRAME_COUNT=$frames
    run_paging "$algorithm"
    label="$name $(paging_name "$algorithm") $frames frames"
    check_equal "$label hits" "$hits" "$HITS"
    check_equal "$label faults" "$faults" "$FAULTS"
    check_equal "$label hits + faults = references" "${#REFS[@]}" $(( HITS + FAULTS ))
}

check_step() {
    local name=$1 refs=$2 frames=$3 algorithm=$4 number=$5 expected=$6 hit=$7 replaced=$8 label

    read -ra REFS <<< "$refs"
    FRAME_COUNT=$frames
    run_paging "$algorithm"
    label="$name $(paging_name "$algorithm") step $number"
    check_equal "$label frames" "$expected" "$(frames_text $(( number - 1 )))"
    check_equal "$label hit" "$hit" "${STEP_HIT[number - 1]}"
    check_equal "$label replaced" "$replaced" "${STEP_REPLACED[number - 1]}"
}

echo "== Page replacement =="
TEXTBOOK="7 0 1 2 0 3 0 4 2 3 0 3 2 1 2 0 1 7 0 1"
check_paging P1 "$TEXTBOOK" 3 "$FIFO" 5 15
check_paging P1 "$TEXTBOOK" 3 "$LRU" 8 12
check_step P1 "$TEXTBOOK" 3 "$FIFO" 1 "7 - -" 0 -1
check_step P1 "$TEXTBOOK" 3 "$FIFO" 4 "2 0 1" 0 7
check_step P1 "$TEXTBOOK" 3 "$FIFO" 5 "2 0 1" 1 -1
check_step P1 "$TEXTBOOK" 3 "$FIFO" 6 "2 3 1" 0 0
check_step P1 "$TEXTBOOK" 3 "$LRU" 6 "2 0 3" 0 1
check_step P1 "$TEXTBOOK" 3 "$LRU" 7 "2 0 3" 1 -1

BELADY="1 2 3 4 1 2 5 1 2 3 4 5"
check_paging P2 "$BELADY" 3 "$FIFO" 3 9
check_paging P2 "$BELADY" 4 "$FIFO" 2 10
check_paging P2 "$BELADY" 3 "$LRU" 2 10
check_paging P2 "$BELADY" 4 "$LRU" 4 8

check_paging "P3 same page" "1 1 1 1" 2 "$FIFO" 3 1
check_paging "P3 same page" "1 1 1 1" 2 "$LRU" 3 1
check_paging "P4 one frame" "1 2 1 2" 1 "$FIFO" 0 4
check_paging "P4 one frame" "1 2 1 2" 1 "$LRU" 0 4
check_paging "P5 more frames than pages" "1 2 3 1 2 3" 5 "$FIFO" 3 3
check_paging "P5 more frames than pages" "1 2 3 1 2 3" 5 "$LRU" 3 3
check_step P5 "1 2 3 1 2 3" 5 "$LRU" 6 "1 2 3 - -" 1 -1

check_step P6 "1 2 3 1 4" 3 "$FIFO" 5 "4 2 3" 0 1
check_step P6 "1 2 3 1 4" 3 "$LRU" 5 "1 4 3" 0 2

echo "== Optimal page replacement =="
check_paging P7 "$TEXTBOOK" 3 "$OPTIMAL" 11 9
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 4 "2 0 1" 0 7
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 6 "2 0 3" 0 1
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 8 "2 4 3" 0 0
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 11 "2 0 3" 0 4
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 14 "2 0 1" 0 3
check_step P7 "$TEXTBOOK" 3 "$OPTIMAL" 18 "7 0 1" 0 2
check_paging P8 "$BELADY" 3 "$OPTIMAL" 5 7
check_paging P8 "$BELADY" 4 "$OPTIMAL" 6 6
check_step P9 "1 2 3 4 1 2" 3 "$OPTIMAL" 4 "1 2 4" 0 3
check_step P9 "1 2 3 4 1 2" 3 "$FIFO" 4 "4 2 3" 0 1
check_step P9 "1 2 3 4 1 2" 3 "$LRU" 4 "4 2 3" 0 1
check_paging "P10 repeated" "1 1 2 2 1 3 1" 2 "$OPTIMAL" 4 3

echo "== Number parsing =="
check_parse() {
    local name=$1 text=$2 expected=$3

    if parse_int "$text" 0 100; then
        check_equal "$name" "$expected" "ok $VALUE"
    else
        check_equal "$name" "$expected" "rejected"
    fi
}
check_parse "parse '12'" "12" "ok 12"
check_parse "parse '007'" "007" "ok 7"
check_parse "parse '' rejected" "" rejected
check_parse "parse 'abc' rejected" "abc" rejected
check_parse "parse '12a' rejected" "12a" rejected
check_parse "parse '3.5' rejected" "3.5" rejected
check_parse "parse '-1' below min rejected" "-1" rejected
check_parse "parse '101' above max rejected" "101" rejected
check_parse "parse huge number rejected" "99999999999999999999" rejected

finish_tests "Algorithm unit tests"

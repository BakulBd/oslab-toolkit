#!/usr/bin/env bash

export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
source "$SCRIPT_DIR/scheduling_lib.sh"

COMPARE=6

parse_process() {
    local -a parts
    local index=$1 fields=3

    (( NEED_PRIORITY )) && fields=4
    read -ra parts <<< "${LINE//,/ }"
    (( ${#parts[@]} == fields )) || return 1
    [[ "${parts[0]}" =~ ^[A-Za-z0-9]{1,6}$ ]] || return 1
    parse_int "${parts[1]}" 0 "$MAX_TIME" || return 1
    P_AT[index]=$VALUE
    parse_int "${parts[2]}" 1 "$MAX_TIME" || return 1
    P_BT[index]=$VALUE
    P_PR[index]=0
    if (( NEED_PRIORITY )); then
        parse_int "${parts[3]}" 0 "$MAX_PRIORITY" || return 1
        P_PR[index]=$VALUE
    fi
    P_ID[index]=${parts[0]}
}

id_already_used() {
    local count=$1 id=$2 i

    for (( i = 0; i < count; i++ )); do
        [ "${P_ID[i]}" = "$id" ] && return 0
    done
    return 1
}

read_one_process() {
    local index=$1 format="ID ARRIVAL BURST" example="P1 0 5" limits

    limits="ID: 1-$(( ID_SIZE - 1 )) letters/digits, arrival 0-$MAX_TIME, burst 1-$MAX_TIME"
    if (( NEED_PRIORITY )); then
        format+=" PRIORITY" example+=" 2" limits+=", priority 0-$MAX_PRIORITY"
    fi
    while read_line "Process $(( index + 1 )) ($format): "; do
        if ! parse_process "$index"; then
            echo "Invalid. Example: $example  ($limits)"
        elif id_already_used "$index" "${P_ID[index]}"; then
            echo "Process ID '${P_ID[index]}' is already used. Choose another ID."
        else
            return 0
        fi
    done
    return 1
}

read_input() {
    local choice=$1 i

    NEED_PRIORITY=$(( choice == PRIORITY || choice == COMPARE ))
    read_number "Number of processes (1-$MAX_PROCESSES): " 1 "$MAX_PROCESSES" || return 1
    N=$NUMBER
    P_ID=() P_AT=() P_BT=() P_PR=()
    (( NEED_PRIORITY )) && echo "Lower priority number = higher priority."
    for (( i = 0; i < N; i++ )); do
        read_one_process "$i" || return 1
    done
    if (( choice == RR || choice == COMPARE )); then
        read_number "Time quantum (1-$MAX_QUANTUM): " 1 "$MAX_QUANTUM" || return 1
        QUANTUM=$NUMBER
    fi
}

simulate() {
    run_schedule "$N" "$1"
    print_schedule "$N" "$1"
}

compare_all() {
    local algorithm
    local -a rows=()

    for algorithm in "$FCFS" "$SJF" "$SRTF" "$PRIORITY" "$RR"; do
        simulate "$algorithm"
        rows+=("$(printf '%-26s %16s %13s' "$(algorithm_name "$algorithm")" "$AVG_TAT" "$AVG_WT")")
    done
    printf '\n===== Comparison =====\n'
    printf '%-26s %16s %13s\n' Algorithm "Avg turnaround" "Avg waiting"
    printf '%s\n' "${rows[@]}"
}

show_menu() {
    echo
    echo "------ CPU Scheduling Simulator ------"
    echo "(Simulation only: this does not change the real Linux scheduler.)"
    echo "1. FCFS (First Come, First Served)"
    echo "2. SJF (Shortest Job First, non-preemptive)"
    echo "3. SRTF (Shortest Remaining Time First, preemptive)"
    echo "4. Priority (non-preemptive)"
    echo "5. Round Robin"
    echo "6. Run all five and compare"
    echo "0. Back to main menu"
}

while true; do
    show_menu
    read_number "Choose an option: " 0 "$COMPARE" || break
    (( NUMBER == 0 )) && break
    choice=$NUMBER
    read_input "$choice" || break
    if (( choice == COMPARE )); then
        compare_all
    else
        simulate "$choice"
    fi
done

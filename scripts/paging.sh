#!/usr/bin/env bash

export LC_ALL=C
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
source "$SCRIPT_DIR/paging_lib.sh"

parse_references() {
    local -a tokens
    local token

    REFS=()
    read -ra tokens <<< "${LINE//,/ }"
    for token in "${tokens[@]}"; do
        if (( ${#REFS[@]} == MAX_REFS )); then
            echo "Too many pages. The maximum is $MAX_REFS."
            return 1
        fi
        if ! parse_int "$token" 0 "$MAX_PAGE"; then
            echo "'$token' is not a page number from 0 to $MAX_PAGE."
            return 1
        fi
        REFS+=("$VALUE")
    done
    if (( ${#REFS[@]} == 0 )); then
        echo "The reference string is empty."
        return 1
    fi
}

read_references() {
    while read_line "Page reference string (e.g. 7 0 1 2 0 3): "; do
        parse_references && return 0
    done
    return 1
}

simulate() {
    run_paging "$1"
    print_paging "$1"
}

compare_all() {
    local algorithm
    local -a rows=()

    for algorithm in "$FIFO" "$LRU" "$OPTIMAL"; do
        simulate "$algorithm"
        rows+=("$(printf '%-28s %6d %8d' "$(paging_name "$algorithm")" "$HITS" "$FAULTS")")
    done
    printf '\n===== Comparison (%d frames) =====\n' "$FRAME_COUNT"
    printf '%-28s %6s %8s\n' Algorithm Hits Faults
    printf '%s\n' "${rows[@]}"
}

show_menu() {
    echo
    echo "------ Page Replacement Simulator ------"
    echo "(Simulation only: this does not change real Linux memory management.)"
    echo "1. FIFO (First In, First Out)"
    echo "2. LRU (Least Recently Used)"
    echo "3. Optimal (replace the page used farthest in the future)"
    echo "4. Run all three and compare"
    echo "0. Back to main menu"
}

while true; do
    show_menu
    read_number "Choose an option: " 0 4 || break
    (( NUMBER == 0 )) && break
    choice=$NUMBER
    read_references || break
    read_number "Number of frames (1-10): " 1 "$MAX_FRAMES" || break
    FRAME_COUNT=$NUMBER
    if (( choice == 4 )); then
        compare_all
    else
        simulate "$choice"
    fi
done

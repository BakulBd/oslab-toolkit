#!/usr/bin/env bash

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$PROJECT_DIR/scripts/common.sh"

show_main_menu() {
    echo
    echo "=========================================="
    echo "        OSLab Toolkit  (CSE 402)"
    echo "=========================================="
    echo "1. Linux System Monitor        (real data)"
    echo "2. CPU Scheduling Simulator    (simulation)"
    echo "3. Page Replacement Simulator  (simulation)"
    echo "0. Exit"
}

run_module() {
    local script="$PROJECT_DIR/scripts/$1.sh"

    if [ -r "$script" ]; then
        bash "$script"
    else
        echo "scripts/$1.sh is missing."
    fi
}

main() {
    while true; do
        show_main_menu
        read_number "Choose an option: " 0 3 || break
        case "$NUMBER" in
            1) run_module monitor ;;
            2) run_module scheduler ;;
            3) run_module paging ;;
            0) break ;;
        esac
    done
    echo "Goodbye."
}

main

#!/usr/bin/env bash
# OSLab Toolkit - main menu.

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

run_program() {
    local program="$PROJECT_DIR/bin/$1"

    if [ -x "$program" ]; then
        "$program"
    else
        echo "'$1' is not built yet. Run 'make' in $PROJECT_DIR first."
    fi
}

main() {
    while true; do
        show_main_menu
        read_number "Choose an option: " 0 3 || break
        case "$NUMBER" in
            1) echo "System Monitor: coming in Stage 2." ;;
            2) echo "CPU Scheduling: coming in Stage 3." ;;
            3) echo "Page Replacement: coming in Stage 4." ;;
            0) break ;;
        esac
    done
    echo "Goodbye."
}

main

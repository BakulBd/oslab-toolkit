#!/usr/bin/env bash
# Linux System Monitor - menu.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
source "$SCRIPT_DIR/monitor_lib.sh"

show_monitor_menu() {
    echo
    echo "------ Linux System Monitor (real data from this computer) ------"
    echo "1. Show CPU usage"
    echo "2. Show memory (RAM) usage"
    echo "3. Show disk usage"
    echo "4. List running processes"
    echo "5. Save measurements to CSV  ($LOG_FILE)"
    echo "6. Set alert thresholds      (now: CPU ${CPU_THRESHOLD}%, memory ${MEM_THRESHOLD}%)"
    echo "7. Watch CPU and memory with alerts"
    echo "0. Back to main menu"
}

ask_interval_and_count() {
    read_number "Seconds between measurements (1-3600): " 1 3600 || return 1
    INTERVAL=$NUMBER
    read_number "Number of measurements (1-1000): " 1 1000 || return 1
    COUNT=$NUMBER
}

log_to_csv() {
    ask_interval_and_count || return 1
    echo "Saving $COUNT measurements to $LOG_FILE ..."
    monitor_loop "$INTERVAL" "$COUNT" save && echo "Done. Open the file with: cat $LOG_FILE"
}

watch_with_alerts() {
    ask_interval_and_count || return 1
    monitor_loop "$INTERVAL" "$COUNT" nosave
}

set_thresholds() {
    read_number "CPU alert threshold in percent (1-100): " 1 100 || return 1
    CPU_THRESHOLD=$NUMBER
    read_number "Memory alert threshold in percent (1-100): " 1 100 || return 1
    MEM_THRESHOLD=$NUMBER
    if save_thresholds; then
        echo "Saved to $CONFIG_FILE"
    else
        echo "Could not save to $CONFIG_FILE (thresholds kept for this session only)."
    fi
}

main() {
    load_thresholds
    while true; do
        show_monitor_menu
        read_number "Choose an option: " 0 7 || return 0
        case "$NUMBER" in
            1) show_cpu_usage ;;
            2) show_memory_usage ;;
            3) show_disk_usage ;;
            4) show_processes ;;
            5) log_to_csv ;;
            6) set_thresholds ;;
            7) watch_with_alerts ;;
            0) return 0 ;;
        esac
    done
}

main

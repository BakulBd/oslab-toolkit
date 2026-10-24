#!/usr/bin/env bash
# Tests for scripts/monitor_lib.sh using fake /proc files with known values.

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$TEST_DIR/test_helpers.sh"
source "$TEST_DIR/../scripts/monitor_lib.sh"

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

echo "== CPU usage calculation =="
# total1 = 1000, idle1 = 800; total2 = 1200, idle2 = 900
# busy change = 200 - 100 = 100, so 100 / 200 = 50.0%
check_equal "simple CPU example" "50.0" \
    "$(cpu_percent_between 'cpu  100 0 100 800 0 0 0 0 0 0' 'cpu  150 0 150 900 0 0 0 0 0 0')"

# total1 = 1000, idle1 = 600 + 50 = 650; total2 = 1200, idle2 = 660 + 60 = 720
# total change = 200, idle change = 70, busy change = 130, so 65.0%
check_equal "iowait counts as idle" "65.0" \
    "$(cpu_percent_between 'cpu 200 50 100 600 50 0 0 0 0 0' 'cpu 290 50 130 660 60 5 5 0 0 0')"

# guest time is already inside user time, so it must not be added again
check_equal "guest columns ignored" "50.0" \
    "$(cpu_percent_between 'cpu  100 0 100 800 0 0 0 0 0 0' 'cpu  150 0 150 900 0 0 0 0 5000 5000')"

cpu_percent_between 'cpu 1 2 3 4 5 6 7 8' 'cpu 1 2 3 4 5 6 7 8' > /dev/null
check_equal "identical readings rejected (no division by zero)" "1" "$?"

cpu_percent_between '' '' > /dev/null
check_equal "empty readings rejected" "1" "$?"

PROC_STAT="$WORK_DIR/missing_stat"
output=$(show_cpu_usage)
check_equal "missing /proc/stat returns error" "1" "$?"
check_contains "missing /proc/stat message" "CPU usage unavailable" "$output"
PROC_STAT=/proc/stat

echo "== Memory =="
cat > "$WORK_DIR/meminfo" << 'EOF'
MemTotal:        8192000 kB
MemFree:         1000000 kB
MemAvailable:    2048000 kB
Buffers:          100000 kB
EOF
PROC_MEMINFO="$WORK_DIR/meminfo"
# used = 8192000 - 2048000 = 6144000 kB = 75.0%
check_equal "memory stats from fake meminfo" "8192000 2048000 6144000 75.0" "$(get_memory_stats)"
output=$(show_memory_usage)
check_contains "total RAM in MiB (8192000 / 1024)" "Total RAM     : 8000 MiB" "$output"
check_contains "used RAM in MiB" "Used RAM      : 6000 MiB (75.0%)" "$output"
check_contains "available RAM in MiB" "Available RAM : 2000 MiB" "$output"

printf 'MemTotal: 8192000 kB\nMemFree: 1000 kB\n' > "$WORK_DIR/meminfo_no_available"
PROC_MEMINFO="$WORK_DIR/meminfo_no_available"
get_memory_stats > /dev/null
check_equal "missing MemAvailable line rejected" "1" "$?"

printf 'MemTotal: abc kB\nMemAvailable: 10 kB\n' > "$WORK_DIR/meminfo_bad"
PROC_MEMINFO="$WORK_DIR/meminfo_bad"
get_memory_stats > /dev/null
check_equal "non-numeric value rejected" "1" "$?"

PROC_MEMINFO="$WORK_DIR/missing_meminfo"
output=$(show_memory_usage)
check_equal "missing /proc/meminfo returns error" "1" "$?"
check_contains "missing /proc/meminfo message" "Memory information unavailable" "$output"
PROC_MEMINFO=/proc/meminfo

echo "== Missing commands =="
output=$(PATH="$WORK_DIR"; show_processes)
check_contains "ps not found" "Process list unavailable" "$output"
output=$(PATH="$WORK_DIR"; show_disk_usage)
check_contains "df not found" "Disk usage unavailable" "$output"

echo "== Thresholds and alerts =="
CPU_THRESHOLD=80
MEM_THRESHOLD=80
check_equal "CPU above threshold" "CPU" "$(alert_status 90.5 50.0)"
check_equal "memory above threshold" "MEM" "$(alert_status 10.0 80.1)"
check_equal "both above threshold" "CPU+MEM" "$(alert_status 99.0 99.0)"
check_equal "equal to threshold is not an alert" "OK" "$(alert_status 80 80.0)"
check_equal "unavailable data is not an alert" "OK" "$(alert_status NA NA)"
check_contains "alert message text" "ALERT: CPU usage 90.5% is above the 80% threshold" "$(print_alerts 90.5 50)"

CONFIG_FILE="$WORK_DIR/thresholds.conf"
printf 'CPU_THRESHOLD=70\nMEM_THRESHOLD=abc\n' > "$CONFIG_FILE"
load_thresholds
check_equal "valid CPU threshold loaded" "70" "$CPU_THRESHOLD"
check_equal "invalid memory threshold ignored" "80" "$MEM_THRESHOLD"

printf 'CPU_THRESHOLD=$(touch %s/hacked)\nMEM_THRESHOLD=150\n' "$WORK_DIR" > "$CONFIG_FILE"
CPU_THRESHOLD=80
load_thresholds
check_equal "config file is never executed" "no" "$([ -e "$WORK_DIR/hacked" ] && echo yes || echo no)"
check_equal "out-of-range threshold ignored" "80 80" "$CPU_THRESHOLD $MEM_THRESHOLD"

CPU_THRESHOLD=65
MEM_THRESHOLD=75
save_thresholds
CPU_THRESHOLD=1
MEM_THRESHOLD=1
load_thresholds
check_equal "thresholds saved and loaded again" "65 75" "$CPU_THRESHOLD $MEM_THRESHOLD"

echo "== CSV logging =="
LOG_FILE="$WORK_DIR/logs/test.csv"
PROC_MEMINFO="$WORK_DIR/meminfo"
monitor_loop 1 2 save > /dev/null
check_equal "CSV has header + 2 rows" "3" "$(wc -l < "$LOG_FILE")"
check_equal "CSV header" "$CSV_HEADER" "$(head -n 1 "$LOG_FILE")"
check_equal "every row has 8 columns" "8 8 8" "$(awk -F, '{ printf "%s%d", (NR > 1 ? " " : ""), NF }' "$LOG_FILE")"
check_equal "memory columns from fake meminfo" "75.0,6000,8000" "$(sed -n 2p "$LOG_FILE" | cut -d, -f3-5)"
monitor_loop 1 1 save > /dev/null
check_equal "second run appends without a new header" "4" "$(wc -l < "$LOG_FILE")"

PROC_STAT="$WORK_DIR/missing_stat"
PROC_MEMINFO="$WORK_DIR/missing_meminfo"
LOG_FILE="$WORK_DIR/na.csv"
monitor_loop 1 1 save > /dev/null
check_equal "unavailable data written as NA" "NA,NA,NA,NA" "$(sed -n 2p "$LOG_FILE" | cut -d, -f2-5)"
PROC_STAT=/proc/stat
PROC_MEMINFO=/proc/meminfo

LOG_FILE="/proc/oslab_cannot_write/test.csv"
output=$(monitor_loop 1 1 save)
check_equal "unwritable log file returns error" "1" "$?"
check_contains "unwritable log file message" "Cannot write to log file" "$output"

echo "== Real system (values change, so only check they are sensible) =="
cpu=$(get_cpu_usage 1)
check_equal "real CPU usage is between 0 and 100" "yes" \
    "$(awk -v c="$cpu" 'BEGIN { print (c >= 0 && c <= 100) ? "yes" : "no" }')"
read -r total _ <<< "$(get_memory_stats)"
free_total=$(free -k | awk '/^Mem:/ { print $2 }')
check_equal "MemTotal matches 'free -k' total" "$free_total" "$total"

finish_tests "Monitor tests"

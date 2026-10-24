# Linux System Monitor functions. This file is sourced by monitor.sh and the tests.
# All data here is REAL data read from the running Linux system.

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$LIB_DIR")"

PROC_STAT="${PROC_STAT:-/proc/stat}"
PROC_MEMINFO="${PROC_MEMINFO:-/proc/meminfo}"
LOG_FILE="${LOG_FILE:-$PROJECT_DIR/logs/system_log.csv}"
CONFIG_FILE="${CONFIG_FILE:-$PROJECT_DIR/config/thresholds.conf}"
CSV_HEADER="timestamp,cpu_percent,mem_used_percent,mem_used_mib,mem_total_mib,disk_root_percent,process_count,alert"

CPU_THRESHOLD=80
MEM_THRESHOLD=80

is_whole_number() {
    [[ "$1" =~ ^[0-9]+$ ]]
}

is_decimal() {
    [[ "$1" =~ ^[0-9]+(\.[0-9]+)?$ ]]
}

is_percent() {
    [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]] && (( $1 <= 100 ))
}

# ---------- CPU ----------

# Prints the first line of /proc/stat (the total of all CPUs).
read_cpu_line() {
    [ -r "$PROC_STAT" ] || return 1
    grep -m1 '^cpu ' "$PROC_STAT"
}

# Computes CPU usage from two /proc/stat "cpu" lines taken at different times.
# Fields: cpu user nice system idle iowait irq softirq steal ...
# usage = (change in busy time) / (change in total time) * 100
cpu_percent_between() {
    awk -v first="$1" -v second="$2" 'BEGIN {
        split(first, a)
        split(second, b)
        for (i = 2; i <= 9; i++) {
            total1 += a[i]
            total2 += b[i]
        }
        idle1 = a[5] + a[6]
        idle2 = b[5] + b[6]
        total_change = total2 - total1
        idle_change = idle2 - idle1
        if (total_change <= 0)
            exit 1
        printf "%.1f\n", 100 * (total_change - idle_change) / total_change
    }'
}

# Measures CPU usage over a number of seconds (default 1).
get_cpu_usage() {
    local first second

    first=$(read_cpu_line)
    sleep "${1:-1}"
    second=$(read_cpu_line)
    cpu_percent_between "$first" "$second"
}

show_cpu_usage() {
    local usage

    echo "Measuring CPU usage over 1 second (two readings of $PROC_STAT)..."
    if usage=$(get_cpu_usage 1); then
        echo "CPU usage: ${usage}%"
    else
        echo "CPU usage unavailable: could not read valid data from $PROC_STAT."
        return 1
    fi
}

# ---------- Memory ----------

# Prints the value (in kB) of one key from /proc/meminfo, e.g. MemTotal.
read_meminfo_kb() {
    local value

    [ -r "$PROC_MEMINFO" ] || return 1
    value=$(awk -v key="$1:" '$1 == key { print $2; exit }' "$PROC_MEMINFO")
    is_whole_number "$value" || return 1
    echo "$value"
}

# Prints: total_kb available_kb used_kb used_percent
get_memory_stats() {
    local total available used percent

    total=$(read_meminfo_kb MemTotal) || return 1
    available=$(read_meminfo_kb MemAvailable) || return 1
    (( total > 0 && available <= total )) || return 1
    used=$(( total - available ))
    percent=$(awk -v u="$used" -v t="$total" 'BEGIN { printf "%.1f", 100 * u / t }')
    echo "$total $available $used $percent"
}

kb_to_mib() {
    echo $(( $1 / 1024 ))
}

show_memory_usage() {
    local stats total available used percent

    if ! stats=$(get_memory_stats); then
        echo "Memory information unavailable: could not read MemTotal/MemAvailable from $PROC_MEMINFO."
        return 1
    fi
    read -r total available used percent <<< "$stats"
    echo "Total RAM     : $(kb_to_mib "$total") MiB"
    echo "Used RAM      : $(kb_to_mib "$used") MiB (${percent}%)"
    echo "Available RAM : $(kb_to_mib "$available") MiB"
    echo "(Used = MemTotal - MemAvailable, read from $PROC_MEMINFO)"
}

# ---------- Disk ----------

show_disk_usage() {
    local output

    if ! command -v df > /dev/null; then
        echo "Disk usage unavailable: the 'df' command was not found."
        return 1
    fi
    output=$(df -h -x tmpfs -x devtmpfs -x squashfs -x efivarfs -x overlay 2> /dev/null)
    if [ -z "$output" ]; then
        echo "Disk usage unavailable: 'df' returned no data."
        return 1
    fi
    echo "$output"
}

# Prints the used percentage of the root (/) file system, without the % sign.
get_root_disk_percent() {
    command -v df > /dev/null || return 1
    df -P / 2> /dev/null | awk 'NR == 2 { sub("%", "", $5); print $5; found = 1 } END { exit !found }'
}

# ---------- Processes ----------

count_processes() {
    command -v ps > /dev/null || return 1
    ps -e --no-headers | wc -l
}

show_processes() {
    local count

    if ! count=$(count_processes); then
        echo "Process list unavailable: the 'ps' command was not found."
        return 1
    fi
    echo "Total running processes: $count"
    echo "Top 15 processes by CPU usage (%CPU = average since the process started):"
    ps -eo pid,ppid,user,stat,%cpu,%mem,comm --sort=-%cpu | head -n 16
}

# ---------- Thresholds and alerts ----------

# Reads thresholds from the config file. The file is parsed, never executed.
load_thresholds() {
    local value

    [ -r "$CONFIG_FILE" ] || return 0
    value=$(grep -m1 '^CPU_THRESHOLD=' "$CONFIG_FILE" | cut -d= -f2)
    is_percent "$value" && CPU_THRESHOLD=$value
    value=$(grep -m1 '^MEM_THRESHOLD=' "$CONFIG_FILE" | cut -d= -f2)
    is_percent "$value" && MEM_THRESHOLD=$value
    return 0
}

save_thresholds() {
    mkdir -p "$(dirname "$CONFIG_FILE")" || return 1
    printf 'CPU_THRESHOLD=%s\nMEM_THRESHOLD=%s\n' "$CPU_THRESHOLD" "$MEM_THRESHOLD" > "$CONFIG_FILE"
}

# Succeeds when value is a number strictly greater than limit.
is_above() {
    is_decimal "$1" || return 1
    awk -v value="$1" -v limit="$2" 'BEGIN { exit !(value > limit) }'
}

# Prints OK, CPU, MEM or CPU+MEM depending on which thresholds are exceeded.
alert_status() {
    local cpu=$1 mem=$2 status=""

    is_above "$cpu" "$CPU_THRESHOLD" && status="CPU"
    if is_above "$mem" "$MEM_THRESHOLD"; then
        status="${status:+$status+}MEM"
    fi
    echo "${status:-OK}"
}

print_alerts() {
    local cpu=$1 mem=$2

    if is_above "$cpu" "$CPU_THRESHOLD"; then
        echo "  *** ALERT: CPU usage ${cpu}% is above the ${CPU_THRESHOLD}% threshold ***"
    fi
    if is_above "$mem" "$MEM_THRESHOLD"; then
        echo "  *** ALERT: Memory usage ${mem}% is above the ${MEM_THRESHOLD}% threshold ***"
    fi
}

# ---------- Sampling and CSV logging ----------

# Takes one measurement. CPU usage is measured over the interval (in seconds).
# Results are stored in SAMPLE_* variables. Missing data is stored as NA.
take_sample() {
    local stats total available used

    SAMPLE_CPU=$(get_cpu_usage "$1") || SAMPLE_CPU="NA"
    SAMPLE_TIME=$(date '+%Y-%m-%d %H:%M:%S')
    if stats=$(get_memory_stats); then
        read -r total available used SAMPLE_MEM <<< "$stats"
        SAMPLE_MEM_USED=$(kb_to_mib "$used")
        SAMPLE_MEM_TOTAL=$(kb_to_mib "$total")
    else
        SAMPLE_MEM="NA"
        SAMPLE_MEM_USED="NA"
        SAMPLE_MEM_TOTAL="NA"
    fi
    SAMPLE_DISK=$(get_root_disk_percent) || SAMPLE_DISK="NA"
    SAMPLE_PROCS=$(count_processes) || SAMPLE_PROCS="NA"
    SAMPLE_ALERT=$(alert_status "$SAMPLE_CPU" "$SAMPLE_MEM")
}

sample_as_csv() {
    echo "$SAMPLE_TIME,$SAMPLE_CPU,$SAMPLE_MEM,$SAMPLE_MEM_USED,$SAMPLE_MEM_TOTAL,$SAMPLE_DISK,$SAMPLE_PROCS,$SAMPLE_ALERT"
}

prepare_log_file() {
    mkdir -p "$(dirname "$LOG_FILE")" 2> /dev/null || return 1
    if [ ! -s "$LOG_FILE" ]; then
        echo "$CSV_HEADER" > "$LOG_FILE" 2> /dev/null || return 1
    fi
    [ -w "$LOG_FILE" ]
}

# Takes count samples, interval seconds apart. save_mode is "save" or "nosave".
monitor_loop() {
    local interval=$1 count=$2 save_mode=$3 i

    if [ "$save_mode" = "save" ] && ! prepare_log_file; then
        echo "Cannot write to log file: $LOG_FILE"
        return 1
    fi
    for (( i = 1; i <= count; i++ )); do
        take_sample "$interval"
        echo "[$i/$count] $SAMPLE_TIME  CPU: ${SAMPLE_CPU}%  MEM: ${SAMPLE_MEM}%  Status: $SAMPLE_ALERT"
        print_alerts "$SAMPLE_CPU" "$SAMPLE_MEM"
        if [ "$save_mode" = "save" ]; then
            sample_as_csv >> "$LOG_FILE"
        fi
    done
}

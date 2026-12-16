MAX_PROCESSES=20
ID_SIZE=7
MAX_TIME=1000
MAX_PRIORITY=99
MAX_QUANTUM=100
FCFS=1
SJF=2
SRTF=3
PRIORITY=4
RR=5
QUANTUM=2
GANTT_ROW=10

P_ID=() P_AT=() P_BT=() P_PR=() P_RT=() P_CT=() P_TAT=() P_WT=() P_DONE=()
G_ID=() G_START=() G_END=()

algorithm_name() {
    case $1 in
        "$SJF") echo "SJF (non-preemptive)" ;;
        "$SRTF") echo "SRTF (preemptive SJF)" ;;
        "$PRIORITY") echo "Priority (non-preemptive)" ;;
        "$RR") echo "Round Robin (q=$QUANTUM)" ;;
        *) echo "FCFS" ;;
    esac
}

# ties fall back to arrival time, then to the order the processes were entered
runs_before() {
    local a=$1 b=$2 algorithm=$3

    if (( algorithm == SJF && P_BT[a] != P_BT[b] )); then
        (( P_BT[a] < P_BT[b] )); return
    fi
    if (( algorithm == SRTF && P_RT[a] != P_RT[b] )); then
        (( P_RT[a] < P_RT[b] )); return
    fi
    if (( algorithm == PRIORITY && P_PR[a] != P_PR[b] )); then
        (( P_PR[a] < P_PR[b] )); return
    fi
    (( P_AT[a] < P_AT[b] ))
}

pick_next() {
    local n=$1 time=$2 algorithm=$3 i best=-1

    for (( i = 0; i < n; i++ )); do
        (( P_DONE[i] || P_AT[i] > time )) && continue
        if (( best == -1 )) || runs_before "$i" "$best" "$algorithm"; then
            best=$i
        fi
    done
    NEXT=$best
}

earliest_waiting_arrival() {
    local n=$1 after=${2:--1} i earliest=-1

    for (( i = 0; i < n; i++ )); do
        (( P_DONE[i] || P_AT[i] <= after )) && continue
        if (( earliest == -1 || P_AT[i] < earliest )); then
            earliest=${P_AT[i]}
        fi
    done
    EARLIEST=$earliest
}

add_slot() {
    local last=$(( ${#G_ID[@]} - 1 ))

    if (( last >= 0 )) && [ "${G_ID[last]}" = "$1" ] && (( G_END[last] == $2 )); then
        G_END[last]=$3
        return
    fi
    G_ID+=("$1")
    G_START+=("$2")
    G_END+=("$3")
}

run_cpu() {
    local i=$1 start=$2 length=$3

    add_slot "${P_ID[i]}" "$start" $(( start + length ))
    (( P_RT[i] -= length ))
    if (( P_RT[i] == 0 )); then
        P_CT[i]=$(( start + length ))
        P_TAT[i]=$(( P_CT[i] - P_AT[i] ))
        P_WT[i]=$(( P_TAT[i] - P_BT[i] ))
        P_DONE[i]=1
        (( FINISHED++ ))
    fi
}

go_idle() {
    earliest_waiting_arrival "$1"
    add_slot IDLE "$TIME" "$EARLIEST"
    TIME=$EARLIEST
}

run_non_preemptive() {
    local n=$1 algorithm=$2

    while (( FINISHED < n )); do
        pick_next "$n" "$TIME" "$algorithm"
        if (( NEXT == -1 )); then
            go_idle "$n"
            continue
        fi
        run_cpu "$NEXT" "$TIME" "${P_BT[NEXT]}"
        (( TIME += P_BT[NEXT] ))
    done
}

# SRTF can only change its choice when a process arrives or one finishes
run_srtf() {
    local n=$1 length

    while (( FINISHED < n )); do
        pick_next "$n" "$TIME" "$SRTF"
        if (( NEXT == -1 )); then
            go_idle "$n"
            continue
        fi
        length=${P_RT[NEXT]}
        earliest_waiting_arrival "$n" "$TIME"
        if (( EARLIEST != -1 && EARLIEST - TIME < length )); then
            length=$(( EARLIEST - TIME ))
        fi
        run_cpu "$NEXT" "$TIME" "$length"
        (( TIME += length ))
    done
}

admit_arrivals() {
    local i

    for i in "${ORDER[@]}"; do
        if (( !P_QUEUED[i] && P_AT[i] <= TIME )); then
            QUEUE+=("$i")
            P_QUEUED[i]=1
        fi
    done
}

# new arrivals join the queue before the process that was just preempted
run_round_robin() {
    local n=$1 i length
    local -a P_QUEUED=() QUEUE=() ORDER

    ORDER=($(for (( i = 0; i < n; i++ )); do echo "${P_AT[i]} $i"; done | sort -n -k1,1 -k2,2 | cut -d' ' -f2))
    while (( FINISHED < n )); do
        admit_arrivals
        if (( ${#QUEUE[@]} == 0 )); then
            go_idle "$n"
            continue
        fi
        i=${QUEUE[0]}
        QUEUE=("${QUEUE[@]:1}")
        length=$(( P_RT[i] < QUANTUM ? P_RT[i] : QUANTUM ))
        run_cpu "$i" "$TIME" "$length"
        (( TIME += length ))
        admit_arrivals
        (( P_DONE[i] )) || QUEUE+=("$i")
    done
}

run_schedule() {
    local n=$1 algorithm=$2 i

    for (( i = 0; i < n; i++ )); do
        P_RT[i]=${P_BT[i]} P_CT[i]=0 P_TAT[i]=0 P_WT[i]=0 P_DONE[i]=0
    done
    G_ID=() G_START=() G_END=()
    TIME=0 FINISHED=0
    case $algorithm in
        "$SRTF") run_srtf "$n" ;;
        "$RR") run_round_robin "$n" ;;
        *) run_non_preemptive "$n" "$algorithm" ;;
    esac
}

compute_averages() {
    local n=$1 i total_tat=0 total_wt=0

    for (( i = 0; i < n; i++ )); do
        (( total_tat += P_TAT[i], total_wt += P_WT[i] ))
    done
    AVG_TAT=$(awk -v t="$total_tat" -v n="$n" 'BEGIN { printf "%.2f", t / n }')
    AVG_WT=$(awk -v t="$total_wt" -v n="$n" 'BEGIN { printf "%.2f", t / n }')
}

print_table() {
    local n=$1 algorithm=$2 i

    if (( algorithm == PRIORITY )); then
        printf '%-8s %8s %6s %9s %11s %11s %8s\n' Process Arrival Burst Priority Completion Turnaround Waiting
        for (( i = 0; i < n; i++ )); do
            printf '%-8s %8d %6d %9d %11d %11d %8d\n' "${P_ID[i]}" "${P_AT[i]}" "${P_BT[i]}" \
                "${P_PR[i]}" "${P_CT[i]}" "${P_TAT[i]}" "${P_WT[i]}"
        done
        return
    fi
    printf '%-8s %8s %6s %11s %11s %8s\n' Process Arrival Burst Completion Turnaround Waiting
    for (( i = 0; i < n; i++ )); do
        printf '%-8s %8d %6d %11d %11d %8d\n' "${P_ID[i]}" "${P_AT[i]}" "${P_BT[i]}" \
            "${P_CT[i]}" "${P_TAT[i]}" "${P_WT[i]}"
    done
}

print_gantt() {
    local first last i count=${#G_ID[@]}

    echo "Gantt chart:"
    for (( first = 0; first < count; first += GANTT_ROW )); do
        last=$(( first + GANTT_ROW < count ? first + GANTT_ROW : count ))
        (( first > 0 )) && echo
        printf '+'
        for (( i = first; i < last; i++ )); do printf -- '--------+'; done
        printf '\n|'
        for (( i = first; i < last; i++ )); do printf ' %-6s |' "${G_ID[i]}"; done
        printf '\n+'
        for (( i = first; i < last; i++ )); do printf -- '--------+'; done
        printf '\n%-9d' "${G_START[first]}"
        for (( i = first; i < last; i++ )); do printf '%-9d' "${G_END[i]}"; done
        printf '\n'
    done
}

print_schedule() {
    local n=$1 algorithm=$2

    compute_averages "$n"
    printf '\n===== %s =====\n' "$(algorithm_name "$algorithm")"
    print_gantt
    printf '\n'
    print_table "$n" "$algorithm"
    printf '\nAverage turnaround time: %s\n' "$AVG_TAT"
    printf 'Average waiting time:    %s\n' "$AVG_WT"
}

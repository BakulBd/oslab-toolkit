MAX_FRAMES=10
MAX_REFS=50
MAX_PAGE=99
EMPTY=-1
FIFO=1
LRU=2
OPTIMAL=3

paging_name() {
    case $1 in
        "$LRU") echo "LRU (Least Recently Used)" ;;
        "$OPTIMAL") echo "Optimal (farthest next use)" ;;
        *) echo "FIFO (First In, First Out)" ;;
    esac
}

find_page() {
    local page=$1 i

    for (( i = 0; i < FRAME_COUNT; i++ )); do
        if (( FRAMES[i] == page )); then
            SLOT=$i
            return
        fi
    done
    SLOT=-1
}

next_use() {
    local page=$1 from=$2 k

    for (( k = from; k < ${#REFS[@]}; k++ )); do
        if (( REFS[k] == page )); then
            NEXT_USE=$k
            return
        fi
    done
    NEXT_USE=${#REFS[@]}
}

choose_frame() {
    local algorithm=$1 t=$2 i victim=0 farthest=-1

    for (( i = 0; i < FRAME_COUNT; i++ )); do
        if (( FRAMES[i] == EMPTY )); then
            SLOT=$i
            return
        fi
        if (( algorithm == OPTIMAL )); then
            next_use "${FRAMES[i]}" $(( t + 1 ))
            (( NEXT_USE > farthest )) && victim=$i farthest=$NEXT_USE
        else
            (( STAMP[i] < STAMP[victim] )) && victim=$i
        fi
    done
    SLOT=$victim
}

run_paging() {
    local algorithm=$1 t n=${#REFS[@]}

    FRAMES=() STAMP=()
    for (( t = 0; t < FRAME_COUNT; t++ )); do
        FRAMES[t]=$EMPTY STAMP[t]=0
    done
    STEP_PAGE=() STEP_HIT=() STEP_REPLACED=() STEP_FRAMES=()
    HITS=0 FAULTS=0
    for (( t = 0; t < n; t++ )); do
        STEP_PAGE[t]=${REFS[t]}
        STEP_REPLACED[t]=$EMPTY
        find_page "${REFS[t]}"
        if (( SLOT != -1 )); then
            STEP_HIT[t]=1
            (( HITS++ ))
            # FIFO keeps the load time, LRU refreshes it on every use
            (( algorithm == LRU )) && STAMP[SLOT]=$t
        else
            STEP_HIT[t]=0
            (( FAULTS++ ))
            choose_frame "$algorithm" "$t"
            STEP_REPLACED[t]=${FRAMES[SLOT]}
            FRAMES[SLOT]=${REFS[t]}
            STAMP[SLOT]=$t
        fi
        STEP_FRAMES[t]="${FRAMES[*]}"
    done
}

print_paging() {
    local algorithm=$1 t i total=${#REFS[@]} frame
    local -a row

    printf '\n===== %s, %d frames =====\n' "$(paging_name "$algorithm")" "$FRAME_COUNT"
    printf '%-5s %-5s |' Step Page
    for (( i = 1; i <= FRAME_COUNT; i++ )); do
        printf ' F%-2d' "$i"
    done
    printf ' | %-6s %s\n' Result Replaced
    for (( t = 0; t < total; t++ )); do
        printf '%-5d %-5d |' $(( t + 1 )) "${STEP_PAGE[t]}"
        read -ra row <<< "${STEP_FRAMES[t]}"
        for frame in "${row[@]}"; do
            if (( frame == EMPTY )); then printf ' %-3s' -; else printf ' %-3d' "$frame"; fi
        done
        if (( STEP_HIT[t] )); then printf ' | %-6s' HIT; else printf ' | %-6s' FAULT; fi
        (( STEP_REPLACED[t] != EMPTY )) && printf ' %d' "${STEP_REPLACED[t]}"
        printf '\n'
    done
    printf '\nTotal references: %d\n' "$total"
    printf 'Page hits:        %d\n' "$HITS"
    printf 'Page faults:      %d\n' "$FAULTS"
    awk -v h="$HITS" -v f="$FAULTS" -v n="$total" \
        'BEGIN { printf "Hit ratio:        %.2f%%\nFault ratio:      %.2f%%\n", 100 * h / n, 100 * f / n }'
}

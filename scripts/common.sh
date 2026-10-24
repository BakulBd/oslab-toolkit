# Shared helpers for the Bash scripts. This file is sourced, not run directly.

# Reads a whole number from min to max and stores it in NUMBER.
# Returns 1 when there is no more input (Ctrl+D or end of a piped file).
read_number() {
    local prompt=$1 min=$2 max=$3 input

    while true; do
        printf '%s' "$prompt"
        if ! read -r input && [ -z "$input" ]; then
            echo
            return 1
        fi
        if [[ "$input" =~ ^(0|[1-9][0-9]{0,5})$ ]] && (( input >= min && input <= max )); then
            NUMBER=$input
            return 0
        fi
        echo "Invalid input. Enter a whole number from $min to $max."
    done
}

pause() {
    printf 'Press Enter to continue...'
    read -r _ || echo
}

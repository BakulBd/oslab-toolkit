LINE_SIZE=256

read_line() {
    local prompt=$1

    printf '%s' "$prompt"
    if ! IFS= read -r LINE && [ -z "$LINE" ]; then
        echo
        return 1
    fi
    if (( ${#LINE} >= LINE_SIZE - 1 )); then
        echo "Input line is too long."
        LINE=""
        return 0
    fi
    LINE="${LINE#"${LINE%%[![:space:]]*}"}"
    LINE="${LINE%"${LINE##*[![:space:]]}"}"
    return 0
}

parse_int() {
    local text=$1 min=$2 max=$3 value

    [[ "$text" =~ ^[+-]?[0-9]{1,9}$ ]] || return 1
    value=$(( 10#${text#[+-]} ))
    [[ "$text" == -* ]] && value=$(( -value ))
    (( value >= min && value <= max )) || return 1
    VALUE=$value
}

read_number() {
    local prompt=$1 min=$2 max=$3

    while read_line "$prompt"; do
        if parse_int "$LINE" "$min" "$max"; then
            NUMBER=$VALUE
            return 0
        fi
        echo "Invalid input. Enter a whole number from $min to $max."
    done
    return 1
}

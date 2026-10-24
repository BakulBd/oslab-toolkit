# Small test helpers shared by the Bash test scripts.

PASS_COUNT=0
FAIL_COUNT=0

check_equal() {
    local name=$1 expected=$2 actual=$3

    if [ "$expected" = "$actual" ]; then
        PASS_COUNT=$(( PASS_COUNT + 1 ))
        echo "PASS: $name"
    else
        FAIL_COUNT=$(( FAIL_COUNT + 1 ))
        echo "FAIL: $name"
        echo "      expected: [$expected]"
        echo "      actual:   [$actual]"
    fi
}

# Passes when the text contains the pattern (fixed string, not a regex).
check_contains() {
    local name=$1 pattern=$2 text=$3

    if grep -qF -- "$pattern" <<< "$text"; then
        check_equal "$name" "found" "found"
    else
        check_equal "$name" "text containing '$pattern'" "$text"
    fi
}

finish_tests() {
    echo "----------------------------------------"
    echo "$1: $PASS_COUNT passed, $FAIL_COUNT failed"
    [ "$FAIL_COUNT" -eq 0 ]
}

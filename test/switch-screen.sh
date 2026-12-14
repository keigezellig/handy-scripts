#!/bin/sh
set -eu

SCRIPT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)/switch-screen
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT HUP INT TERM

mkdir "$TEMP_DIR/bin"
CALL_LOG="$TEMP_DIR/calls"
OUTPUT="$TEMP_DIR/output"
export CALL_LOG

cat > "$TEMP_DIR/bin/uname" <<'EOF'
#!/bin/sh
printf '%s\n' Linux
EOF

cat > "$TEMP_DIR/bin/ddcutil" <<'EOF'
#!/bin/sh

is_present() {
    case "|${PRESENT_SERIALS-}|" in
        *"|$1|"*) return 0 ;;
        *) return 1 ;;
    esac
}

command=$1
shift
feature=
value=
serial=

if [ "$command" = "setvcp" ]; then
    feature=$1
    value=$2
    shift 2
fi

while [ "$#" -gt 0 ]; do
    case "$1" in
        --sn)
            serial=$2
            shift 2
            ;;
        *)
            shift
            ;;
    esac
done

if [ "$command" = "setvcp" ]; then
    printf 'setvcp %s %s %s\n' "$serial" "$feature" "$value" >> "$CALL_LOG"
fi

if ! is_present "$serial"; then
    printf '%s\n' 'Display not found' >&2
    exit 1
fi

if [ "$command" = "setvcp" ] && [ "$serial" = "${FAIL_SET_SERIAL-}" ]; then
    printf '%s\n' 'ddc_write_only_with_retry: Remote I/O error' >&2
    exit 1
fi
EOF

chmod +x "$TEMP_DIR/bin/uname" "$TEMP_DIR/bin/ddcutil"

run_switch() {
    PATH="$TEMP_DIR/bin:$PATH" \
        PRESENT_SERIALS="${PRESENT_SERIALS-}" \
        FAIL_SET_SERIAL="${FAIL_SET_SERIAL-}" \
        "$SCRIPT" "$@"
}

: > "$CALL_LOG"
if PRESENT_SERIALS=LEFT123 run_switch home LEFT123 RIGHT456 > "$OUTPUT" 2>&1; then
    printf '%s\n' 'Expected a missing display to fail before switching.'
    exit 1
fi
if grep -q '^setvcp ' "$CALL_LOG"; then
    printf '%s\n' 'A display was switched even though the other display was missing.'
    exit 1
fi
grep -Fq 'Display not found' "$OUTPUT"

: > "$CALL_LOG"
PRESENT_SERIALS='LEFT123|RIGHT456' run_switch work LEFT123 RIGHT456 > "$OUTPUT" 2>&1
grep -Fqx 'setvcp RIGHT456 0x60 0x1b' "$CALL_LOG"
grep -Fqx 'setvcp LEFT123 0x60 0x11' "$CALL_LOG"

: > "$CALL_LOG"
if PRESENT_SERIALS='LEFT123|RIGHT456' FAIL_SET_SERIAL=RIGHT456 \
    run_switch work LEFT123 RIGHT456 > "$OUTPUT" 2>&1; then
    printf '%s\n' 'Expected a failed DDC write to fail the switch command.'
    exit 1
fi
set_count=$(grep -c '^setvcp ' "$CALL_LOG" || true)
if [ "$set_count" -ne 1 ]; then
    printf '%s\n' "Expected one write attempt after a DDC failure, got $set_count."
    exit 1
fi
grep -Fq 'Remote I/O error' "$OUTPUT"

printf '%s\n' 'switch-screen regression tests passed'

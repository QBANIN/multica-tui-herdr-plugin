#!/bin/sh
# Tests open.sh against a stub `herdr` that records its argv.
# Stub behaviour via env: EXISTING_PANE (id running multicatui),
# SPLIT_FAIL=1, RUN_FAIL=1.
set -eu

cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

bin="$tmp/bin"
mkdir -p "$bin"
log="$tmp/herdr.log"
: > "$log"

cat > "$bin/herdr" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >> "$log"
case "\$1 \$2" in
pane\ list)
	if [ "\${LIST_FAIL:-}" = 1 ]; then exit 1; fi
	if [ -n "\${EXISTING_PANE:-}" ]; then
		printf '%s' "{\"result\":{\"panes\":[{\"pane_id\":\"\$EXISTING_PANE\"},{\"pane_id\":\"pane-1\"}]}}"
	else
		printf '%s' '{"result":{"panes":[{"pane_id":"pane-1"}]}}'
	fi
	;;
pane\ process-info)
	if [ "\$4" = "\${EXISTING_PANE:-__none__}" ]; then
		printf '%s' '{"result":{"process_info":{"foreground":"multicatui"}}}'
	else
		printf '%s' '{"result":{"process_info":{"foreground":"sh"}}}'
	fi
	;;
pane\ split)
	[ "\${SPLIT_FAIL:-}" = 1 ] && exit 1
	printf '%s' '{"result":{"type":"pane_info","pane":{"pane_id":"pane-42"}}}'
	;;
pane\ run) if [ "\${RUN_FAIL:-}" = 1 ]; then exit 1; fi ;;
esac
EOF
chmod +x "$bin/herdr"
: > "$bin/multicatui"
chmod +x "$bin/multicatui"
# jq is needed by open.sh; the real one stays on the test PATH.

fail() { echo "FAIL: $1" >&2; exit 1; }
reset() { : > "$log"; unset EXISTING_PANE SPLIT_FAIL RUN_FAIL LIST_FAIL; }
run_open() { PATH="$bin:$PATH" HERDR_BIN_PATH="$bin/herdr" HERDR_PANE_ID=pane-1 sh open.sh; }
run_open_no_pane() { PATH="$bin:$PATH" HERDR_BIN_PATH="$bin/herdr" env -u HERDR_PANE_ID sh open.sh; }
# Happy path: dedup finds nothing, split right 0.5 without focus, run in new pane.
reset
run_open
grep -qx 'pane split --pane pane-1 --direction right --ratio 0.5 --no-focus' "$log" \
	|| fail "split args wrong: $(cat "$log")"
grep -qx 'pane run pane-42 multicatui' "$log" || fail "run args wrong: $(cat "$log")"
grep -q '^pane focus' "$log" && fail "must not focus on happy path: $(cat "$log")"

# Dedup: existing multicatui pane is focused, no split/run.
reset; export EXISTING_PANE=pane-9
run_open
grep -qx 'pane focus pane-9' "$log" || fail "dedup must focus existing pane: $(cat "$log")"
grep -q '^pane split' "$log" && fail "dedup must not split: $(cat "$log")"

# Missing multicatui: exit 127, no herdr call at all.
reset
mkdir -p "$tmp/herdr-only"; ln -sf "$bin/herdr" "$tmp/herdr-only/herdr"
rc=0
PATH="$tmp/herdr-only:$PATH" HERDR_BIN_PATH="$tmp/herdr-only/herdr" HERDR_PANE_ID=pane-1 sh open.sh 2>/dev/null || rc=$?
[ "$rc" = 127 ] || fail "missing multicatui should exit 127, got $rc"
[ ! -s "$log" ] || fail "no herdr call when multicatui missing: $(cat "$log")"

# Missing jq: exit 127.
reset
mkdir -p "$tmp/nojq"
ln -sf "$(command -v sh)" "$tmp/nojq/sh"
ln -sf "$(command -v grep)" "$tmp/nojq/grep"
ln -sf "$bin/herdr" "$tmp/nojq/herdr"; ln -sf "$bin/multicatui" "$tmp/nojq/multicatui"
rc=0
PATH="$tmp/nojq" HERDR_BIN_PATH="$tmp/nojq/herdr" HERDR_PANE_ID=pane-1 sh open.sh 2>/dev/null || rc=$?
[ "$rc" = 127 ] || fail "missing jq should exit 127, got $rc"

# Split failure: exit 1, no pane run.
reset; export SPLIT_FAIL=1
if run_open 2>/dev/null; then fail "split failure should exit non-zero"; fi
grep -q '^pane run' "$log" && fail "no run after failed split: $(cat "$log")"

# Run failure: exit 1, new pane closed.
reset; export RUN_FAIL=1
if run_open 2>/dev/null; then fail "run failure should exit non-zero"; fi
grep -qx 'pane close pane-42' "$log" || fail "failed run must close new pane: $(cat "$log")"

# Missing herdr: exit 1.
if PATH="$bin:$PATH" HERDR_BIN_PATH="$tmp/no-herdr" HERDR_PANE_ID=pane-1 sh open.sh 2>/dev/null; then
	fail "missing herdr should exit non-zero"
fi


# HERDR_PANE_ID unset: fall back to --current (decision: spec's "exit 1" case
# is a missing herdr binary, covered above).
reset
run_open_no_pane
grep -qx 'pane split --current --direction right --ratio 0.5 --no-focus' "$log" \
	|| fail "unset HERDR_PANE_ID should split --current: $(cat "$log")"

# pane list failure: warn, skip dedup, still split.
reset; export LIST_FAIL=1
run_open 2>"$tmp/stderr.txt"
grep -q 'warning: .*pane list' "$tmp/stderr.txt" || fail "pane list failure must warn: $(cat "$tmp/stderr.txt")"
grep -qx 'pane split --pane pane-1 --direction right --ratio 0.5 --no-focus' "$log" \
	|| fail "split should still happen after pane list failure: $(cat "$log")"
echo "open_test: ok"

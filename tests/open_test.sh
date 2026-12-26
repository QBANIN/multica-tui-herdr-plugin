#!/bin/sh
# Tests open.sh against a stub `herdr` that records its argv.
set -eu

cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

bin="$tmp/bin"
mkdir -p "$bin"
log="$tmp/herdr.log"
: > "$log"

# Stub herdr: log argv, answer `pane split` with JSON like the real CLI.
cat > "$bin/herdr" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >> "$log"
if [ "\$1" = "pane" ] && [ "\$2" = "split" ]; then
	printf '%s' '{"result":{"type":"pane_info","pane":{"pane_id":"pane-42"}}}'
fi
EOF
chmod +x "$bin/herdr"
# Stub multicatui: presence only, open.sh checks it on PATH.
: > "$bin/multicatui"
chmod +x "$bin/multicatui"

fail() { echo "FAIL: $1" >&2; exit 1; }

# Happy path: split right without focus, then run multicatui in the new pane.
PATH="$bin:$PATH" HERDR_BIN_PATH="$bin/herdr" sh open.sh
grep -qx 'pane split --current --direction right --no-focus' "$log" \
	|| fail "split args wrong: $(cat "$log")"
grep -qx 'pane run pane-42 multicatui' "$log" \
	|| fail "run args wrong: $(cat "$log")"

# Missing multicatui: fail before splitting.
: > "$log"
# Missing multicatui: fail before splitting (herdr-only PATH).
mkdir -p "$tmp/herdr-only"
ln -s "$bin/herdr" "$tmp/herdr-only/herdr"
: > "$log"
if PATH="$tmp/herdr-only:/usr/bin:/bin" HERDR_BIN_PATH="$tmp/herdr-only/herdr" sh open.sh 2>/dev/null; then
	fail "missing multicatui should exit 1"
fi
[ ! -s "$log" ] || fail "split must not run when multicatui is missing"

# Missing herdr: fail before anything else.
if PATH="$bin:/usr/bin:/bin" HERDR_BIN_PATH="$tmp/no-herdr" sh open.sh 2>/dev/null; then
	fail "missing herdr should exit 1"
fi

echo "open_test: ok"

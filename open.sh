#!/bin/sh
# Open `multicatui` in a new pane split to the right of the current pane,
# without moving focus. Herdr injects HERDR_BIN_PATH and HERDR_PANE_ID
# into action commands. See README.md / PRIV-244 spec.
set -eu

herdr_bin=${HERDR_BIN_PATH:-herdr}

if ! command -v multicatui >/dev/null 2>&1; then
	echo "multicatui not found on PATH (install: see README)" >&2
	exit 127
fi
if ! command -v jq >/dev/null 2>&1; then
	echo "jq not found on PATH (install: see README)" >&2
	exit 127
fi
if ! command -v "$herdr_bin" >/dev/null 2>&1; then
	echo "herdr not found in PATH (set HERDR_BIN_PATH)" >&2
	exit 1
fi

# Deduplication: if a pane already runs multicatui, focus it instead of
# splitting a second one.
pane_list=$("$herdr_bin" pane list 2>/dev/null || true)
if [ -z "$pane_list" ]; then
	echo "warning: 'herdr pane list' failed or empty; skipping dedup" >&2
fi
for pane_id in $(printf '%s' "$pane_list" | jq -r '.result.panes[]?.pane_id // empty' 2>/dev/null); do
	info=$("$herdr_bin" pane process-info --pane "$pane_id" 2>/dev/null || true)
	# Match only the foreground process, not any word in process info.
	fg=$(printf '%s' "$info" | jq -r '.result.process_info.foreground // .result.foreground // empty' 2>/dev/null)
	if [ "$fg" = multicatui ]; then
		"$herdr_bin" pane focus "$pane_id"
		exit 0
	fi
done
if [ -n "${HERDR_PANE_ID:-}" ]; then
	target="--pane $HERDR_PANE_ID"
else
	target="--current"
fi

# Split: --no-focus is a `herdr pane split` flag, not a multicatui flag.
# shellcheck disable=SC2086 # $target is exactly one flag (+ optional id)
split_output=$("$herdr_bin" pane split $target --direction right --ratio 0.5 --no-focus) \
pane_id=$(printf '%s' "$split_output" | jq -r '.result.pane.pane_id // empty')
if [ -z "$pane_id" ]; then
	echo "could not parse pane_id from pane split output: $split_output" >&2
	exit 1
fi

# pane run submits the text plus Enter in one call, so no shell is needed.
if ! "$herdr_bin" pane run "$pane_id" multicatui; then
	"$herdr_bin" pane close "$pane_id" || true
	exit 1
fi

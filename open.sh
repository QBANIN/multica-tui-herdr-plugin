#!/bin/sh
# Open `multicatui` in a new pane split to the right of the current pane,
# without moving focus. Herdr injects HERDR_BIN_PATH and HERDR_PANE_ID
# into action commands; --current resolves the calling pane.
set -eu

herdr_bin=${HERDR_BIN_PATH:-herdr}

if ! command -v "$herdr_bin" >/dev/null 2>&1; then
	echo "herdr not found in PATH (set HERDR_BIN_PATH)" >&2
	exit 1
fi
if ! command -v multicatui >/dev/null 2>&1; then
	echo "multicatui not found in PATH" >&2
	exit 1
fi

split_output=$("$herdr_bin" pane split --current --direction right --no-focus)

# `pane split` prints JSON; the new pane id is in its "pane_id" field.
pane_id=$(printf '%s' "$split_output" | sed -n 's/.*"pane_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
if [ -z "$pane_id" ]; then
	echo "could not parse pane_id from pane split output: $split_output" >&2
	exit 1
fi

# pane run submits the text plus Enter in one call, so no shell is needed.
"$herdr_bin" pane run "$pane_id" multicatui

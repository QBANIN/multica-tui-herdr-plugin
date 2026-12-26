# Multica TUI — Herdr plugin

A [Herdr](https://herdr.dev) plugin that opens [`multicatui`](https://github.com/QBANIN/Multica-TUI)
(the Multica TUI client) in a new pane split to the right of the current one,
without stealing focus. No Go code, no changes to the `multicatui` binary.

Requires Herdr **0.7.0+** — placeholder from the spec; confirm the oldest
working version at PoC (see checklist below) and update `min_herdr_version`.

## Requirements

- `herdr` on `PATH` (the plugin calls it via `HERDR_BIN_PATH`, injected by Herdr)
- `multicatui` on `PATH`
- `jq` on `PATH`
- Linux or macOS (the action runs a POSIX `sh` script)

## Install

```sh
herdr plugin install --ref v0.1.0 QBANIN/multica-tui-herdr-plugin --yes
```

Tag `v0.1.0` is created at release; until then use `--ref main` or `herdr plugin link`.

For local development, link the working tree instead:

```sh
herdr plugin link /path/to/multica-tui-herdr-plugin
herdr plugin action list --plugin qbanin.multica-tui
herdr plugin action invoke qbanin.multica-tui.open
```

## Keybind

The plugin ships a default keybinding in `herdr-plugin.toml`:
`prefix+m` → `qbanin.multica-tui.open`. Override it in your Herdr config
(`~/.config/herdr/config.toml`) — see [`examples/config.toml`](examples/config.toml).

## How it works

The manifest declares one action, `open`, run as `sh open.sh` (an argv array;
Herdr does not run commands through a shell). `open.sh`:

1. Verifies `multicatui` and `jq` are on `PATH` (missing → exit `127`, no pane).
2. Deduplicates: `herdr pane list` + `pane process-info` — if a pane already
   runs `multicatui`, focuses it and exits `0` without splitting.
3. Runs `herdr pane split --pane $HERDR_PANE_ID --direction right --ratio 0.5
   --no-focus` (`--current` when `HERDR_PANE_ID` is unset) — `--no-focus` is a
   `herdr pane split` flag, not a `multicatui` flag.
4. Parses the new pane id (`.result.pane.pane_id`) with `jq` and runs
   `herdr pane run <pane_id> multicatui`; on failure, closes the new pane
   and exits `1`.

## PoC checklist (manual, needs a real `herdr` binary)

Unverified in CI — this environment has no `herdr` binary, so the script is
tested against a stub instead. Verify by hand:

- [ ] Install the plugin and invoke `qbanin.multica-tui.open` (action or keybind):
      a new pane appears on the right running `multicatui`.
- [ ] Focus stays in the original pane after the split (`--no-focus`).
- [ ] `multicatui` renders its alt-screen TUI in the new pane; quitting it
      returns the pane to a shell.
- [ ] Scrollback in the `multicatui` pane scrolls (mouse wheel / scroll keys)
      without leaving the alt-screen while the TUI is running.
- [ ] Detach (`prefix+q`) and reattach (`herdr`): the `multicatui` pane and
      its session survive, and the plugin can be invoked again.
- [ ] With `multicatui` or `jq` missing from `PATH`, the action exits 127 and
      does not split a pane.
- [ ] Second `prefix+m` focuses the existing `multicatui` pane, no new split.

## Tests

```sh
shellcheck open.sh tests/open_test.sh
sh tests/open_test.sh          # stub `herdr` recording argv
python3 tests/validate_manifest.py
```

CI runs the same checks on every push and pull request to `main`.

## Out of scope (v1)

Socket/NDJSON client, `HERDR_ENV=1` detection, `multicatui herdr` subcommand —
only after the PoC above passes.

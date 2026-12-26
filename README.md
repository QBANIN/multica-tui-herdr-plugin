# Multica TUI — Herdr plugin

A [Herdr](https://herdr.dev) plugin that opens [`multicatui`](https://github.com/QBANIN/Multica-TUI)
(the Multica TUI client) in a new pane split to the right of the current one,
without stealing focus. No Go code, no changes to the `multicatui` binary.

Requires Herdr **0.9.5+**.

## Requirements

- `herdr` on `PATH` (the plugin calls it via `HERDR_BIN_PATH`, injected by Herdr)
- `multicatui` on `PATH`
- Linux or macOS (the action runs a POSIX `sh` script)

## Install

```sh
herdr plugin install QBANIN/multica-tui-herdr-plugin --yes
```

For local development, link the working tree instead:

```sh
herdr plugin link /path/to/multica-tui-herdr-plugin
herdr plugin action list --plugin multica-tui
herdr plugin action invoke multica-tui.open
```

## Keybind (optional)

Add to your Herdr config (`~/.config/herdr/config.toml`) — see
[`examples/config.toml`](examples/config.toml):

```toml
[[keys.command]]
key = "prefix+m"
type = "plugin_action"
command = "multica-tui.open"
description = "Open Multica TUI"
```

## How it works

The manifest declares one action, `open`, run as `sh open.sh` (an argv array;
Herdr does not run commands through a shell). `open.sh`:

1. Verifies `herdr` and `multicatui` are on `PATH`.
2. Runs `herdr pane split --current --direction right --no-focus` — `--current`
   resolves the calling pane via the injected `HERDR_PANE_ID`, `--no-focus`
   keeps focus in the current pane.
3. Parses the new pane id from the JSON output and runs
   `herdr pane run <pane_id> multicatui`, which submits the command plus
   Enter in one call.

## PoC checklist (manual, needs a real `herdr` binary)

Unverified in CI — this environment has no `herdr` binary, so the script is
tested against a stub instead. Verify by hand:

- [ ] Install the plugin and invoke `multica-tui.open` (action or keybind):
      a new pane appears on the right running `multicatui`.
- [ ] Focus stays in the original pane after the split (`--no-focus`).
- [ ] `multicatui` renders its alt-screen TUI in the new pane; quitting it
      returns the pane to a shell.
- [ ] Scrollback in the `multicatui` pane scrolls (mouse wheel / scroll keys)
      without leaving the alt-screen while the TUI is running.
- [ ] Detach (`prefix+q`) and reattach (`herdr`): the `multicatui` pane and
      its session survive, and the plugin can be invoked again.
- [ ] With `multicatui` missing from `PATH`, the action exits 1 and does
      not split a pane.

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

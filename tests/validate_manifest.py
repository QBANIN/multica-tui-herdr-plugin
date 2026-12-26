#!/usr/bin/env python3
"""Validate herdr-plugin.toml against the Herdr 0.7.0 (placeholder) manifest contract."""
import pathlib
import sys
import tomllib

root = pathlib.Path(__file__).resolve().parent.parent
with (root / "herdr-plugin.toml").open("rb") as f:
    m = tomllib.load(f)

def check(cond, msg):
    if not cond:
        print(f"FAIL: {msg}", file=sys.stderr)
        sys.exit(1)

check(m.get("id") == "qbanin.multica-tui", "id must be qbanin.multica-tui")
check(m.get("name"), "name required")
check(m.get("version"), "version required")
check(m.get("min_herdr_version") == "0.7.0", "min_herdr_version must be 0.7.0 placeholder until PoC confirms it")
check("linux" in m.get("platforms", []), "linux platform required")
check(len(m.get("actions", [])) == 1, "exactly one action expected")
a = m["actions"][0]
check(a.get("id") == "open", "action id must be open")
check("workspace" in a.get("contexts", []), "action must be usable from workspace context")
check(a.get("command") == ["sh", "open.sh"], "action command must be ['sh', 'open.sh']")
check((root / "open.sh").is_file(), "open.sh must exist")
check((root / "examples" / "config.toml").is_file(), "examples/config.toml must exist")

# Example keybind must reference the qualified id plugin.id.action.
cfg = tomllib.loads((root / "examples" / "config.toml").read_text())
kb = cfg.get("keys", {}).get("command", [])
check(len(kb) == 1, "example config must bind exactly one command")
check(kb[0].get("type") == "plugin_action", "example bind type must be plugin_action")
check(kb[0].get("command") == "qbanin.multica-tui.open", "example bind must use qualified id qbanin.multica-tui.open")
check(kb[0].get("key"), "example bind needs a key")

# Default keybinding ships in the manifest (PRIV-244).
keys = m.get("keys", {}).get("command", [])
check(len(keys) == 1, "manifest must bind exactly one default key")
check(keys[0].get("key") == "prefix+m", "default key must be prefix+m")
check(keys[0].get("type") == "plugin_action", "default bind type must be plugin_action")
check(keys[0].get("command") == "qbanin.multica-tui.open", "default bind must use qbanin.multica-tui.open")

print("validate_manifest: ok")

import json
from pathlib import Path
import subprocess
import sys

home = Path(sys.argv[1])
merger = Path(sys.argv[2])
theme_path = Path(sys.argv[3])
seed = home / "seed.json"
target = home / ".claude/settings.json"

managed = {
    "theme": "custom:catppuccin-mocha",
    "editorMode": "vim",
    "permissions": {"defaultMode": "auto"},
    "worktree": {"baseRef": "head"},
}
seed.write_text(json.dumps(managed))


def run():
    return subprocess.run(
        [sys.executable, str(merger), str(seed), str(target)],
        capture_output=True,
        text=True,
    )


# Activation created the file from the real seed.
activated = json.loads(target.read_text())
assert activated["theme"].startswith("custom:catppuccin-")
assert activated["permissions"]["defaultMode"] == "auto"
assert activated["worktree"]["baseRef"] == "head"

# Managed keys win; Claude-owned keys and sibling nested keys survive.
state = {
    "theme": "dark-ansi",
    "worktree": {"baseRef": "fresh"},
    "permissions": {"defaultMode": "manual", "allow": ["Bash(ls)"]},
    "enabledPlugins": {"example@market": True},
    "autoContinueAtUsageLimit": True,
}
target.write_text(json.dumps(state))
result = run()
assert result.returncode == 0, result.stderr
merged = json.loads(target.read_text())
assert merged["theme"] == managed["theme"]
assert merged["worktree"]["baseRef"] == "head"
assert merged["permissions"] == {"defaultMode": "auto", "allow": ["Bash(ls)"]}
assert merged["enabledPlugins"] == state["enabledPlugins"]
assert merged["autoContinueAtUsageLimit"] is True

once = target.read_bytes()
assert run().returncode == 0
assert target.read_bytes() == once

# Invalid JSON and symlinks are left untouched.
target.write_text("{invalid")
assert run().returncode != 0
assert target.read_text() == "{invalid"
target.unlink()
other = home / "other.json"
other.write_text("{}")
target.symlink_to(other)
assert run().returncode != 0
assert target.is_symlink() and other.read_text() == "{}"

# The generated theme matches Claude Code's custom theme schema.
theme = json.loads(theme_path.read_text())
assert theme["base"] == "dark" and theme["name"].startswith("Catppuccin")
overrides = theme["overrides"]
for token in ("text", "error", "success", "diffAdded", "userMessageBackground"):
    assert token in overrides, token
assert all(
    isinstance(v, str) and len(v) == 7 and v.startswith("#") for v in overrides.values()
)

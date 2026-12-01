import json
from pathlib import Path
import subprocess
import sys
import time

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

# The status line script renders model, directory and limits, and tolerates
# absent rate limits and a null context percentage.
status = activated["statusLine"]
assert status["type"] == "command"


def render(payload):
    done = subprocess.run(
        [status["command"]],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        env={"HOME": "/home/example", "PATH": ""},
    )
    assert done.returncode == 0, done.stderr
    return done.stdout


full = render(
    {
        "model": {"display_name": "Sonnet 5.5"},
        "effort": {"level": "xhigh"},
        "session_name": "status line work",
        "prompt_cache": {"warm": False},
        "workspace": {"current_dir": "/home/example/project"},
        "rate_limits": {
            "five_hour": {
                "used_percentage": 23.5,
                "resets_at": int(time.time()) + 7500,
            },
            "seven_day": {"used_percentage": 95.2},
        },
        "context_window": {"used_percentage": 8},
    }
)
for expected in ("Sonnet 5.5", "xhigh", "~/project", "status line work", "5h 24% ↻2h", "cache cold", "5h 24%", "7d 95%", "ctx 8%", "\x1b[31m"):
    assert expected in full, (expected, full)

sparse = render(
    {
        "model": {"display_name": "Sonnet 5.5"},
        "cwd": "/srv/work",
        "context_window": {"used_percentage": None},
    }
)
assert "Sonnet 5.5" in sparse and "/srv/work" in sparse
assert "xhigh" not in sparse and "cache" not in sparse and "↻" not in sparse
assert "5h" not in sparse and "7d" not in sparse and "ctx" not in sparse
assert render({}).strip() == ""
assert "cache warm" in render({"prompt_cache": {"warm": True}})
expired = render({"rate_limits": {"five_hour": {"used_percentage": 5, "resets_at": 1}}})
assert "5h 5%" in expired and "↻" not in expired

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

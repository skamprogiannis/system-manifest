import json
from pathlib import Path
import stat
import subprocess
import sys
import tomllib

home = Path(sys.argv[1])
merger = Path(sys.argv[2])
target = home / ".claude.json"
codex = tomllib.loads((home / ".codex/config.toml").read_text())
original = json.loads(target.read_text())
expected = {
    name: (
        {"type": "http", **server}
        if "url" in server
        else {"type": "stdio", "args": [], **server}
    )
    for name, server in codex["mcp_servers"].items()
    if name != "openaiDeveloperDocs"
}
assert codex["mcp_servers"]["openaiDeveloperDocs"]["url"] == "https://developers.openai.com/mcp"
assert original["mcpServers"] == expected
assert stat.S_IMODE(target.stat().st_mode) == 0o600

seed = home / "seed.json"
seed.write_text(json.dumps(original))
state = {
    "oauthAccount": {"example": "preserve"},
    "projects": {"/example": {"hasTrustDialogAccepted": True}},
    "mcpServers": {
        "custom": {"type": "stdio", "command": "custom"},
        "openaiDeveloperDocs": {"type": "http", "url": "https://developers.openai.com/mcp"},
        "linear": {
            **expected["linear"],
            "headers": {"Authorization": "example-local-header"},
        },
        "etsy": {
            "type": "http",
            "url": "https://old.example.invalid/mcp",
            "headers": {"Authorization": "do-not-carry-to-new-host"},
        },
        "context7": {"type": "stdio", "command": "/old/context7"},
    },
}
target.write_text(json.dumps(state))


def run():
    return subprocess.run(
        [sys.executable, str(merger), str(seed), str(target)],
        capture_output=True,
        text=True,
    )


result = run()
assert result.returncode == 0, result.stderr
merged = json.loads(target.read_text())
assert merged["oauthAccount"] == state["oauthAccount"]
assert merged["projects"] == state["projects"]
assert merged["mcpServers"]["custom"] == state["mcpServers"]["custom"]
assert "openaiDeveloperDocs" not in merged["mcpServers"]
assert merged["mcpServers"]["linear"] == state["mcpServers"]["linear"]
for name in expected.keys() - {"linear"}:
    assert merged["mcpServers"][name] == expected[name]
once = target.read_bytes()
assert run().returncode == 0
assert target.read_bytes() == once

merged["mcpServers"]["openaiDeveloperDocs"] = {
    "type": "http", "url": "https://custom.example.invalid/mcp"
}
target.write_text(json.dumps(merged))
assert run().returncode == 0
assert json.loads(target.read_text())["mcpServers"]["openaiDeveloperDocs"] == merged["mcpServers"]["openaiDeveloperDocs"]

target.write_text("{invalid")
assert run().returncode != 0
assert target.read_text() == "{invalid"
target.write_text('{"mcpServers": []}')
assert run().returncode != 0
assert target.read_text() == '{"mcpServers": []}'
target.unlink()
target.symlink_to(seed)
assert run().returncode != 0
assert target.is_symlink()
assert json.loads(seed.read_text()) == original

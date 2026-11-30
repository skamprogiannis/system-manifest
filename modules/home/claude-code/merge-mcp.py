"""Seed user-scoped MCP servers without replacing Claude's other state."""

import json
import os
from pathlib import Path
import sys
import tempfile


def load_object(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{path}: expected a JSON object")
    return data


def merge(seed_path, target_path):
    seed = load_object(seed_path)["mcpServers"]
    if target_path.is_symlink():
        raise ValueError(f"{target_path}: refusing to replace a symlink")
    current = load_object(target_path) if target_path.exists() else {}
    servers = current.setdefault("mcpServers", {})
    if not isinstance(servers, dict):
        raise ValueError(f"{target_path}: mcpServers must be a JSON object")

    # Retire the previously seeded documentation-only endpoint from user scope.
    # Preserve a custom server using the same name but a different endpoint.
    retired = servers.get("openaiDeveloperDocs")
    if (
        "openaiDeveloperDocs" not in seed
        and isinstance(retired, dict)
        and retired.get("url") == "https://developers.openai.com/mcp"
    ):
        del servers["openaiDeveloperDocs"]

    for name, definition in seed.items():
        previous = servers.get(name)
        # Keep locally configured auth/options only for the same HTTP endpoint.
        # Never carry credentials forward to a different endpoint.
        if (
            definition.get("type") == "http"
            and isinstance(previous, dict)
            and previous.get("type") in ("http", "streamable-http")
            and previous.get("url") == definition["url"]
        ):
            servers[name] = {**previous, **definition}
        else:
            servers[name] = definition

    target_path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(
        prefix=f".{target_path.name}.", dir=target_path.parent
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as output:
            json.dump(current, output, indent=2)
            output.write("\n")
        os.replace(temporary, target_path)
    finally:
        Path(temporary).unlink(missing_ok=True)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: merge-mcp.py SEED TARGET")
    try:
        merge(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError, KeyError) as error:
        sys.exit(f"Claude MCP configuration not updated: {error}")

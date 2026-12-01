"""Apply managed Claude Code settings without replacing user-owned state."""

import copy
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


def merge(seed, current):
    """Managed keys win; keys Claude Code owns are preserved."""
    merged = copy.deepcopy(current)
    for key, value in seed.items():
        if isinstance(value, dict) and isinstance(merged.get(key), dict):
            merged[key] = merge(value, merged[key])
        else:
            merged[key] = copy.deepcopy(value)
    return merged


def write(target_path, data):
    target_path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(
        prefix=f".{target_path.name}.", dir=target_path.parent
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as output:
            json.dump(data, output, indent=2)
            output.write("\n")
        if target_path.exists():
            os.chmod(temporary, target_path.stat().st_mode & 0o777)
        os.replace(temporary, target_path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def main(seed_path, target_path):
    if target_path.is_symlink():
        raise ValueError(f"{target_path}: refusing to replace a symlink")
    seed = load_object(seed_path)
    current = load_object(target_path) if target_path.exists() else {}
    merged = merge(seed, current)
    if merged != current or not target_path.exists():
        write(target_path, merged)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: merge-settings.py SEED TARGET")
    try:
        main(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError) as error:
        sys.exit(f"Claude settings not updated: {error}")

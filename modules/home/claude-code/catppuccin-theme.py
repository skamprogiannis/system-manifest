"""Generate a Claude Code custom theme from the Catppuccin palette."""

import json
from pathlib import Path
import sys


def channels(hex_color):
    value = hex_color.lstrip("#")
    return [int(value[i : i + 2], 16) for i in (0, 2, 4)]


def mix(base, accent, weight):
    """Blend accent into base; used for diff backgrounds the palette lacks."""
    blended = [
        round(b * (1 - weight) + a * weight)
        for b, a in zip(channels(base), channels(accent))
    ]
    return "#" + "".join(f"{c:02x}" for c in blended)


def build(colors, flavor):
    c = {name: entry["hex"] for name, entry in colors.items()}
    overrides = {
        # Text and accents.
        "claude": c["peach"],
        "claudeShimmer": c["rosewater"],
        "text": c["text"],
        "inverseText": c["crust"],
        "inactive": c["overlay1"],
        "inactiveShimmer": c["overlay2"],
        "subtle": c["surface2"],
        "suggestion": c["blue"],
        "permission": c["lavender"],
        "permissionShimmer": c["blue"],
        "remember": c["mauve"],
        # Status.
        "success": c["green"],
        "error": c["red"],
        "warning": c["yellow"],
        "warningShimmer": c["peach"],
        "merged": c["mauve"],
        # Input box and modes.
        "promptBorder": c["surface2"],
        "promptBorderShimmer": c["overlay0"],
        "planMode": c["teal"],
        "autoAccept": c["sapphire"],
        "bashBorder": c["peach"],
        "ide": c["blue"],
        "fastMode": c["peach"],
        "fastModeShimmer": c["yellow"],
        "effortUltra": c["pink"],
        # Diffs: tint the base so syntax and text stay readable.
        "diffAdded": mix(c["base"], c["green"], 0.22),
        "diffRemoved": mix(c["base"], c["red"], 0.22),
        "diffAddedDimmed": mix(c["base"], c["green"], 0.12),
        "diffRemovedDimmed": mix(c["base"], c["red"], 0.12),
        "diffAddedWord": mix(c["base"], c["green"], 0.40),
        "diffRemovedWord": mix(c["base"], c["red"], 0.40),
        # Fullscreen surfaces.
        "userMessageBackground": c["surface0"],
        "userMessageBackgroundHover": c["surface1"],
        "bashMessageBackgroundColor": c["surface0"],
        "memoryBackgroundColor": c["surface0"],
        "selectionBg": c["surface2"],
        "composerSidebarBackground": c["mantle"],
        # Usage meter and speaker labels.
        "rate_limit_fill": c["lavender"],
        "rate_limit_empty": c["surface1"],
        "briefLabelYou": c["blue"],
        "briefLabelClaude": c["peach"],
        # Subagent identity colors.
        "red_FOR_SUBAGENTS_ONLY": c["red"],
        "blue_FOR_SUBAGENTS_ONLY": c["blue"],
        "green_FOR_SUBAGENTS_ONLY": c["green"],
        "yellow_FOR_SUBAGENTS_ONLY": c["yellow"],
        "purple_FOR_SUBAGENTS_ONLY": c["mauve"],
        "orange_FOR_SUBAGENTS_ONLY": c["peach"],
        "pink_FOR_SUBAGENTS_ONLY": c["pink"],
        "cyan_FOR_SUBAGENTS_ONLY": c["sky"],
    }
    rainbow = {
        "red": c["red"],
        "orange": c["peach"],
        "yellow": c["yellow"],
        "green": c["green"],
        "blue": c["blue"],
        "indigo": c["lavender"],
        "violet": c["mauve"],
    }
    for name, color in rainbow.items():
        overrides[f"rainbow_{name}"] = color
        overrides[f"rainbow_{name}_shimmer"] = mix(color, c["text"], 0.35)
    return {"name": f"Catppuccin {flavor.capitalize()}", "base": "dark", "overrides": overrides}


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit("usage: catppuccin-theme.py PALETTE_JSON FLAVOR OUTPUT")
    palette = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    theme = build(palette[sys.argv[2]]["colors"], sys.argv[2])
    Path(sys.argv[3]).write_text(json.dumps(theme, indent=2) + "\n", encoding="utf-8")

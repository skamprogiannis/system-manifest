{
  pkgs,
  lib,
  hostType ? "desktop",
  ...
}:
assert lib.assertMsg (builtins.elem hostType ["desktop" "usb" "laptop"]) "hostType must be \"desktop\", \"usb\", or \"laptop\"."; let
  glass = import ./glass.nix;
  wallpaperContracts = import ./wallpaper/contracts.nix;
  skwdColorContract = wallpaperContracts.skwdColorContract;
  translucenceThemeName = "Translucence.theme.css";
  legacyGeneratedThemeName = "transluence-matugen.theme.css";
  vesktopEnabledThemes = [translucenceThemeName];
  vesktopEnabledThemesJson = builtins.toJSON vesktopEnabledThemes;
  vesktopColorContractJson = builtins.toJSON skwdColorContract;
  vesktopThemeEnforcementJson = builtins.toJSON {
    plugins = {
      ClientTheme = {
        enabled = true;
      };
      VoiceMessages = {
        enabled = true;
      };
    };
    enabledThemes = vesktopEnabledThemes;
    useQuickCss = true;
    transparent = true;
  };
  vesktopLauncherIcon = "${pkgs.vesktop}/share/icons/hicolor/256x256/apps/vesktop.png";
  vesktopGlassOverrides = pkgs.writeText "vesktop-glass-overrides.css" ''
    :root {
      --sidebar-color: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.sidebarSurfacePercent}%, transparent);
      --main-content-color: color-mix(in srgb, var(--bg-3, #1a1b20) ${toString glass.vesktop.mainSurfacePercent}%, transparent);
      --message-color: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.messageSurfacePercent}%, transparent);
      --card-color: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.cardSurfacePercent}%, transparent);
      --card-color-hover: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.cardHoverSurfacePercent}%, transparent);
      --card-color-select: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.cardSelectSurfacePercent}%, transparent);
      --textarea-color: ${glass.vesktop.textareaRgb};
      --textarea-alpha: ${glass.vesktop.textareaAlpha};
      --textarea-alpha-focus: ${glass.vesktop.textareaFocusAlpha};
    }

    div[class*="standardSidebarView_"],
    div[class*="sidebarRegion_"],
    div[class*="sidebarRegionScroller_"],
    div[class*="contentRegion_"],
    div[class*="contentRegionScroller_"] {
      background-color: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.settingsSurfacePercent}%, transparent) !important;
      backdrop-filter: blur(${toString glass.vesktop.settingsBlurPx}px) saturate(${glass.vesktop.settingsSaturate}) !important;
      -webkit-backdrop-filter: blur(${toString glass.vesktop.settingsBlurPx}px) saturate(${glass.vesktop.settingsSaturate}) !important;
      border: 1px solid color-mix(in srgb, var(--accent-2, #b0c6ff) ${toString glass.vesktop.settingsBorderPercent}%, transparent) !important;
    }

    div[class*="menu_"],
    div[class*="popout_"],
    div[class*="userPopout"],
    div[class*="accountProfileCard_"] {
      background-color: color-mix(in srgb, var(--bg-2, #292a2e) ${toString glass.vesktop.popoutSurfacePercent}%, transparent) !important;
      backdrop-filter: blur(${toString glass.vesktop.popoutBlurPx}px) saturate(${glass.vesktop.popoutSaturate}) !important;
      -webkit-backdrop-filter: blur(${toString glass.vesktop.popoutBlurPx}px) saturate(${glass.vesktop.popoutSaturate}) !important;
      border: 1px solid color-mix(in srgb, var(--accent-2, #b0c6ff) ${toString glass.vesktop.popoutBorderPercent}%, transparent) !important;
    }

    div[class*="message_"][class*="mentioned_"],
    li[class*="messageListItem_"] div[class*="mentioned_"] {
      background-color: color-mix(in srgb, var(--accent-4, #38393e) ${toString glass.vesktop.mentionSurfacePercent}%, transparent) !important;
      border-left: 2px solid var(--accent-2, #b0c6ff) !important;
    }
  '';

  regenTransluenceTheme = pkgs.writeShellScriptBin "regen-vesktop-transluence-theme" ''
        set -euo pipefail

        THEME_DIR="$HOME/.config/vesktop/themes"
        SETTINGS_DIR="$HOME/.config/vesktop/settings"
        OUT="$THEME_DIR/${translucenceThemeName}"
        QUICKCSS_OUT="$SETTINGS_DIR/quickCss.css"
        SRC_JSON="$HOME/.cache/DankMaterialShell/dms-colors.json"
        SESSION_JSON="$HOME/.local/state/DankMaterialShell/session.json"
        OVERLAY_STORE="${./vesktop/transluence-matugen.overlay.css}"

        mkdir -p "$THEME_DIR" "$SETTINGS_DIR"
        [ -f "$SRC_JSON" ] || exit 0
        [ -f "$OVERLAY_STORE" ] || exit 0

        normalize_palette() {
          ${pkgs.python3}/bin/python3 - "$SRC_JSON" "$SESSION_JSON" <<'PY'
    import json
    import sys

    source_path, session_path = sys.argv[1:3]
    with open(source_path, encoding="utf-8") as fh:
        document = json.load(fh)

    mode = "dark"
    try:
        with open(session_path, encoding="utf-8") as fh:
            if json.load(fh).get("isLightMode") is True:
                mode = "light"
    except (FileNotFoundError, json.JSONDecodeError, OSError):
        pass

    roles = document.get("colors", {}).get(mode, {})
    role_map = {
        "background": "background",
        "error": "error",
        "inversePrimary": "inverse_primary",
        "onPrimary": "on_primary",
        "outline": "outline",
        "primary": "primary",
        "primaryContainer": "primary_container",
        "surface": "surface",
        "surfaceContainer": "surface_container",
        "surfaceText": "on_surface",
        "surfaceVariant": "surface_variant",
        "surfaceVariantText": "on_surface_variant",
        "tertiary": "tertiary",
        "tertiaryContainer": "tertiary_container",
    }
    palette = {target: roles.get(source) for target, source in role_map.items()
               if isinstance(roles.get(source), str)}
    contract = json.loads(${lib.escapeShellArg vesktopColorContractJson})
    missing = [key for key in contract["requiredTokens"] if key not in palette]
    if missing:
        raise SystemExit("DMS palette is missing required roles: " + ", ".join(missing))
    json.dump(palette, sys.stdout)
    PY
        }

        stable_hash=""
        for _ in $(${pkgs.coreutils}/bin/seq 1 40); do
          hash_a=$(${pkgs.coreutils}/bin/md5sum "$SRC_JSON" | ${pkgs.coreutils}/bin/cut -d' ' -f1)
          ${pkgs.coreutils}/bin/sleep 0.05
          hash_b=$(${pkgs.coreutils}/bin/md5sum "$SRC_JSON" | ${pkgs.coreutils}/bin/cut -d' ' -f1)
          if [ "$hash_a" = "$hash_b" ] && normalize_palette >/dev/null; then
            stable_hash="$hash_a"
            break
          fi
        done
        if [ -z "$stable_hash" ]; then
          echo "regen-vesktop-transluence-theme: skipped because DMS colors never reached the expected schema" >&2
          exit 0
        fi
        PALETTE_JSON=$(${pkgs.coreutils}/bin/mktemp)
        trap '${pkgs.coreutils}/bin/rm -f "$PALETTE_JSON"' EXIT
        normalize_palette > "$PALETTE_JSON"

        accent_hue="220"
        accent_saturation="82%"
        accent_lightness="76%"

        accent_hex=$(${pkgs.python3}/bin/python3 - "$PALETTE_JSON" <<'PY'
    import json
    import sys

    with open(sys.argv[1], encoding="utf-8") as fh:
        data = json.load(fh)
    contract = json.loads(${lib.escapeShellArg vesktopColorContractJson})
    primary = ""
    for token in contract["accentFallbackTokens"]:
        candidate = data.get(token) or ""
        if isinstance(candidate, str) and candidate:
            primary = candidate
            break
    if not isinstance(primary, str):
        raise SystemExit(1)
    print(primary.lstrip("#"))
    PY
        )

        if [ -n "$accent_hex" ]; then
          accent_triplet=$(${pkgs.python3}/bin/python3 - "$accent_hex" <<'PY'
    import colorsys
    import sys

    hexv = sys.argv[1].strip()
    r = int(hexv[0:2], 16) / 255.0
    g = int(hexv[2:4], 16) / 255.0
    b = int(hexv[4:6], 16) / 255.0
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    print(f"{round(h * 360)} {s * 100:.1f}% {l * 100:.1f}%")
    PY
    )
          accent_hue=$(printf '%s' "$accent_triplet" | ${pkgs.coreutils}/bin/cut -d' ' -f1)
          accent_saturation=$(printf '%s' "$accent_triplet" | ${pkgs.coreutils}/bin/cut -d' ' -f2)
          accent_lightness=$(printf '%s' "$accent_triplet" | ${pkgs.coreutils}/bin/cut -d' ' -f3)
        fi

        render_quickcss_source_root() {
          ${pkgs.python3}/bin/python3 - "$PALETTE_JSON" <<'PY'
    import json
    import sys

    with open(sys.argv[1], encoding="utf-8") as fh:
        data = json.load(fh)
    contract = json.loads(${lib.escapeShellArg vesktopColorContractJson})
    missing = [key for key in contract["requiredTokens"] if key not in data]
    if missing:
        raise SystemExit("Invalid normalized DMS colors JSON schema")

    for entry in contract["vesktopMappings"]:
        name = entry["cssVar"]
        token = entry["token"]
        print(f"  --dms-{name[2:]}: {data[token]};")
    PY
        }

        render_theme_bridge_root() {
          cat <<'EOF'
    :root {
      --online-indicator: var(--dms-online-indicator, #43a25a);
      --dnd-indicator: var(--dms-dnd-indicator, #f23f43);
      --idle-indicator: var(--dms-idle-indicator, #f0b232);
      --streaming-indicator: var(--dms-streaming-indicator, #593695);

      --accent-1: var(--dms-accent-1, #c9d0ff);
      --accent-2: var(--dms-accent-2, #b0c6ff);
      --accent-3: var(--dms-accent-3, #b0c6ff);
      --accent-4: var(--dms-accent-4, #38393e);
      --accent-5: var(--dms-accent-5, #4e5058);

      --mention: var(--dms-mention, #17191f);
      --mention-hover: var(--dms-mention-hover, #1e2128);

      --text-0: var(--dms-text-0, #121317);
      --text-1: var(--dms-text-1, #f2f3f5);
      --text-2: var(--dms-text-2, #dbdee1);
      --text-3: var(--dms-text-3, #b5bac1);
      --text-4: var(--dms-text-4, #949ba4);
      --text-5: var(--dms-text-5, #6d727a);

      --bg-1: var(--dms-bg-1, #202225);
      --bg-2: var(--dms-bg-2, #2b2d31);
      --bg-3: var(--dms-bg-3, #1e1f22);
      --bg-4: var(--dms-bg-4, #111214);

      --hover: var(--dms-hover, #35373c);
      --active: var(--dms-active, #3f4248);
      --message-hover: var(--dms-message-hover, #2a2d31);

      --accent-hue: var(--dms-accent-hue, 220);
      --accent-saturation: var(--dms-accent-saturation, 82%);
      --accent-lightness: var(--dms-accent-lightness, 76%);

      --green-to-accent-3-filter: var(--dms-green-to-accent-3-filter, hue-rotate(56deg) saturate(1.43));
      --blurple-to-accent-3-filter: var(--dms-blurple-to-accent-3-filter, hue-rotate(304deg) saturate(0.84) brightness(1.2));
    }
    EOF
        }

        # Keep temp files outside the watched Vesktop paths:
        # - the themes directory is watched as a directory, so temp files there trigger reload flicker
        # - quickCss.css is watched as a file, so replacing it breaks/inconsistently reattaches the watcher
        theme_tmp=$(mktemp)
        quickcss_tmp=$(mktemp)
        src_hash="$stable_hash"
        trap 'rm -f "$PALETTE_JSON" "$theme_tmp" "$quickcss_tmp"' EXIT

        cat > "$theme_tmp" <<EOF
    /**
     * @name Translucence Matugen
     * @description Custom Translucence base with dynamic Matugen source vars bridged from QuickCSS
     * @author skamprogiannis
     * @version 1.7.1
     */

    @import url(https://capnkitten.github.io/BetterDiscord/Themes/Translucence/css/source.css);
    EOF
        printf '\n/* ----- QuickCSS source bridge ----- */\n' >> "$theme_tmp"
        render_theme_bridge_root >> "$theme_tmp"
        printf '\n/* ----- Transluence overlay ----- */\n' >> "$theme_tmp"
        cat "$OVERLAY_STORE" >> "$theme_tmp"
        printf '\n/* ----- Glass token overrides ----- */\n' >> "$theme_tmp"
        cat ${vesktopGlassOverrides} >> "$theme_tmp"

        cat > "$quickcss_tmp" <<EOF
    /* Source hash: $src_hash (~/.cache/DankMaterialShell/dms-colors.json, active-mode DMS palette) */

    /* ----- QuickCSS source vars for the static Translucence bridge ----- */
    :root {
    EOF
        render_quickcss_source_root >> "$quickcss_tmp"
        printf '}\n' >> "$quickcss_tmp"

        cat >> "$quickcss_tmp" <<EOF

    /* ----- Derived accent HSL from Matugen accent ----- */
    :root {
      --dms-accent-hue: $accent_hue;
      --dms-accent-saturation: $accent_saturation;
      --dms-accent-lightness: $accent_lightness;

      /* Keep the non-structural icon filter variables from the old DMS template. */
      --dms-green-to-accent-3-filter: hue-rotate(56deg) saturate(1.43);
      --dms-blurple-to-accent-3-filter: hue-rotate(304deg) saturate(0.84) brightness(1.2);
    }
    EOF

        cleanup_legacy_files() {
          ${pkgs.coreutils}/bin/rm -f \
            "$THEME_DIR/.transluence-matugen.palette.css" \
            "$THEME_DIR/.transluence-matugen.overlay.css" \
            "$THEME_DIR/dank-discord.css" \
            "$THEME_DIR/skwd-matugen.css" \
            "$THEME_DIR/${legacyGeneratedThemeName}" \
            "$THEME_DIR/${legacyGeneratedThemeName}.backup"
        }

        write_if_changed() {
          local src="$1"
          local dst="$2"
          if [ -f "$dst" ] && ${pkgs.diffutils}/bin/cmp -s "$src" "$dst"; then
            rm -f "$src"
            return 0
          fi
          mv "$src" "$dst"
          return 0
        }

        write_in_place_if_changed() {
          local src="$1"
          local dst="$2"
          if [ -f "$dst" ] && ${pkgs.diffutils}/bin/cmp -s "$src" "$dst"; then
            rm -f "$src"
            return 0
          fi
          ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$dst")"
          ${pkgs.coreutils}/bin/cat "$src" > "$dst"
          rm -f "$src"
          return 0
        }

        write_if_changed "$theme_tmp" "$OUT"
        write_in_place_if_changed "$quickcss_tmp" "$QUICKCSS_OUT"
        cleanup_legacy_files
  '';

  vesktopReloadHook = pkgs.writeShellScript "reload-vesktop.sh" ''
    set -euo pipefail
    ${regenTransluenceTheme}/bin/regen-vesktop-transluence-theme
  '';

  vesktopSettingsPatch = builtins.toJSON {
    minimizeToTray = true;
    arRPC = false;
    splashColor = "rgb(15,17,22)";
    splashBackground = "transparent";
    staticTitle = true;
    disableMinSize = false;
    hardwareAcceleration = true;
    discordBranch = "stable";
    tray = true;
    clickTrayToShowHide = false;
    customTitleBar = false;
    disableAutostart = false;
    transparent = true;
    useQuickCss = true;
    enabledThemes = vesktopEnabledThemes;
  };

  vesktopStateSync = pkgs.writeShellScript "vesktop-state-sync" ''
    set -euo pipefail

    policy="''${1:-heal}"
    case "$policy" in
      heal|strict) ;;
      *)
        echo "vesktop-state-sync: unknown JSON policy '$policy' (expected heal or strict)" >&2
        exit 2
        ;;
    esac

    CFG="$HOME/.config/vesktop"
    SETTINGS_DIR="$CFG/settings"
    USER_ASSETS="$CFG/userAssets"
    mkdir -p "$SETTINGS_DIR"

    cleanup_legacy_icon_overrides() {
      rm -f "$USER_ASSETS/tray" "$USER_ASSETS/trayUnread"
      rmdir "$USER_ASSETS" 2>/dev/null || true
    }

    apply_settings_patch() {
      local target="$1"
      local tmp
      tmp=$(mktemp)
      if [ -s "$target" ] && ${pkgs.jq}/bin/jq empty "$target" >/dev/null 2>&1; then
        ${pkgs.jq}/bin/jq --argjson patch '${vesktopSettingsPatch}' '. + $patch' "$target" > "$tmp"
      elif [ -s "$target" ] && [ "$policy" = "strict" ]; then
        echo "vesktop-state-sync: failed to parse authoritative target $target" >&2
        rm -f "$tmp"
        return 1
      else
        printf '%s\n' '${vesktopSettingsPatch}' > "$tmp"
      fi
      mv "$tmp" "$target"
    }

    enforce_theme_settings() {
      local target="$1"
      local tmp
      tmp=$(mktemp)

      if [ -s "$target" ] && ${pkgs.jq}/bin/jq empty "$target" >/dev/null 2>&1; then
        ${pkgs.jq}/bin/jq \
          '.plugins = ((.plugins // {}) + {"ClientTheme": ((.plugins.ClientTheme // {}) + {"enabled": true})})
           | .plugins.VoiceMessages = ((.plugins.VoiceMessages // {}) + {"enabled": true})
           | del(.plugins.ClientTheme.color)
           | .enabledThemes = ${vesktopEnabledThemesJson}
           | .useQuickCss = true
           | .transparent = true' \
          "$target" > "$tmp"
      elif [ -s "$target" ] && [ "$policy" = "strict" ]; then
        echo "vesktop-state-sync: failed to parse authoritative target $target" >&2
        rm -f "$tmp"
        return 1
      else
        printf '%s\n' '${vesktopThemeEnforcementJson}' > "$tmp"
      fi

      mv "$tmp" "$target"
    }

    cleanup_legacy_icon_overrides
    apply_settings_patch "$CFG/settings.json"
    apply_settings_patch "$SETTINGS_DIR/settings.json"
    enforce_theme_settings "$CFG/settings.json"
    enforce_theme_settings "$SETTINGS_DIR/settings.json"
    ${regenTransluenceTheme}/bin/regen-vesktop-transluence-theme
  '';

  vesktopLaunchArgs = lib.optionals (hostType == "usb") [
    "--disable-gpu-rasterization"
    "--disable-zero-copy"
  ];

  vesktopLaunchWrapper = pkgs.writeShellScript "vesktop-launch" ''
    set -euo pipefail
    ${vesktopStateSync} strict
    exec ${pkgs.vesktop}/bin/vesktop ${lib.escapeShellArgs vesktopLaunchArgs} "$@"
  '';
in {
  home.packages = [pkgs.vesktop regenTransluenceTheme];

  home.activation.syncVesktopThemeState = lib.hm.dag.entryAfter ["writeBoundary"] ''
    ${vesktopStateSync} heal
  '';

  # DMS exposes the complete Material palette published by skwd-wall v2.
  # Regenerate Vesktop from that exact palette so shell, borders, and Discord
  # cannot drift onto separate colour sources.
  systemd.user.services.vesktop-palette-sync = {
    Unit = {
      Description = "Regenerate Vesktop theme from DMS palette";
      # Preview bursts must not disable the watcher before the final restore.
      StartLimitIntervalSec = 0;
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${vesktopReloadHook}";
    };
  };

  systemd.user.paths.vesktop-palette-sync = {
    Unit = {
      Description = "Watch DMS palette for Vesktop";
    };
    Path = {
      # DMS publication is the reliable completion signal; its palette is atomically replaced.
      PathChanged = "%h/.cache/DankMaterialShell";
      Unit = "vesktop-palette-sync.service";
    };
    Install = {
      WantedBy = ["graphical-session.target"];
    };
  };

  xdg.desktopEntries.vesktop = {
    name = "Vesktop";
    genericName = "Internet Messenger";
    comment = "Vesktop with transparent background wrapper";
    icon = vesktopLauncherIcon;
    terminal = false;
    categories = ["Network" "InstantMessaging"];
    startupNotify = true;
    settings = {
      StartupWMClass = "Vesktop";
    };
    exec = "${vesktopLaunchWrapper} %U";
    mimeType = ["x-scheme-handler/discord"];
  };
}

{
  config,
  pkgs,
  lib,
  ...
}: let
  glass = import ./glass.nix;
  hyprland-pkg = pkgs.hyprland;
  hyprlandLuaPkg = let
    joined = pkgs.symlinkJoin {
      name = "${hyprland-pkg.name}-lua-config";
      paths = [hyprland-pkg];
      passthru = hyprland-pkg.passthru or {};
      meta =
        (hyprland-pkg.meta or {})
        // {
          mainProgram = "Hyprland";
          outputsToInstall = ["out"];
        };
      postBuild = ''
        rm -f $out/bin/Hyprland $out/bin/hyprland $out/bin/start-hyprland

        cat > $out/bin/Hyprland <<'EOF'
        #!${pkgs.bash}/bin/bash
        set -euo pipefail

        has_config=0
        for arg in "$@"; do
          case "$arg" in
            --config|-c|--config=*|-c=*)
              has_config=1
              break
              ;;
          esac
        done

        if [ "$has_config" -eq 1 ]; then
          exec ${hyprland-pkg}/bin/Hyprland "$@"
        fi

        config_home="''${XDG_CONFIG_HOME:-$HOME/.config}"
        # --config is canonicalized at startup, pinning a Home Manager store file.
        export HYPRLAND_CONFIG="$config_home/hypr/hyprland.lua"
        exec ${hyprland-pkg}/bin/Hyprland "$@"
        EOF
        chmod +x $out/bin/Hyprland

        ln -s Hyprland $out/bin/hyprland

        cat > $out/bin/start-hyprland <<EOF
        #!${pkgs.bash}/bin/bash
        set -euo pipefail

        exec ${hyprland-pkg}/bin/start-hyprland --path "$out/bin/Hyprland" "\$@"
        EOF
        chmod +x $out/bin/start-hyprland
      '';
    };
  in
    joined
    // {
      inherit (hyprland-pkg) version;
      override = _: joined;
    };
  lua = lib.generators.mkLuaInline;
  modKey = key: lua ''mod .. " + ${key}"'';
  execCallback = command: lua "hl.dsp.exec_cmd(${builtins.toJSON command})";
  bind = key: callback: {
    _args = [key callback];
  };
  bindWith = key: callback: options: {
    _args = [key callback options];
  };
  execBind = key: command: bind key (execCallback command);
  execBindWith = key: command: options: bindWith key (execCallback command) options;
  focusDirection = direction: lua ''hl.dsp.focus({ direction = ${builtins.toJSON direction} })'';
  focusWorkspace = workspace: lua ''hl.dsp.focus({ workspace = ${builtins.toJSON workspace} })'';
  cycleWindow = forward:
    lua ''
      function()
        local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
        local window = hl.get_active_window()
        -- Avoid following stale focus onto another workspace or display.
        if not workspace or not window or not window.workspace or window.workspace.id ~= workspace.id then
          return
        end
        hl.dispatch(hl.dsp.window.cycle_next({ next = ${lib.boolToString forward} }))
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
      end
    '';
  moveWindowOrGroupDirection = direction: lua ''hl.dsp.window.move({ direction = ${builtins.toJSON direction}, group_aware = true })'';
  moveWindowMonitor = monitor:
    lua ''
      function()
        if hl.get_monitor(${builtins.toJSON monitor}) == nil then
          return
        end

        pcall(function()
          hl.dispatch(hl.dsp.window.move({ monitor = ${builtins.toJSON monitor} }))
        end)
      end
    '';
  moveWindowPosition = x: y: lua ''hl.dsp.window.move({ x = ${toString x}, y = ${toString y}, relative = true })'';
  moveToWorkspace = workspace: follow: lua ''hl.dsp.window.move({ workspace = ${builtins.toJSON workspace}, follow = ${lib.boolToString follow} })'';
  resizeWindow = x: y: lua ''hl.dsp.window.resize({ x = ${toString x}, y = ${toString y}, relative = true })'';
  toggleSpecialWorkspace = name: lua ''hl.dsp.workspace.toggle_special(${builtins.toJSON name})'';
  fullscreen = mode: lua ''hl.dsp.window.fullscreen({ mode = ${builtins.toJSON mode}, action = "toggle" })'';
  workspaceKeys = [
    {
      key = "1";
      workspace = "1";
    }
    {
      key = "2";
      workspace = "2";
    }
    {
      key = "3";
      workspace = "3";
    }
    {
      key = "4";
      workspace = "4";
    }
    {
      key = "5";
      workspace = "5";
    }
    {
      key = "6";
      workspace = "6";
    }
    {
      key = "7";
      workspace = "7";
    }
    {
      key = "8";
      workspace = "8";
    }
    {
      key = "9";
      workspace = "9";
    }
    {
      key = "0";
      workspace = "10";
    }
  ];
  workspaceBinds = lib.flatten (
    map (
      entry: [
        (bind (modKey entry.key) (focusWorkspace entry.workspace))
        (bind (modKey "SHIFT + ${entry.key}") (moveToWorkspace entry.workspace true))
        (bind (modKey "CTRL + ${entry.key}") (moveToWorkspace entry.workspace false))
      ]
    )
    workspaceKeys
  );
  mediaBinds = [
    (execBindWith "XF86AudioRaiseVolume" "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+" {
      locked = true;
      repeating = true;
    })
    (execBindWith "XF86AudioLowerVolume" "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-" {
      locked = true;
      repeating = true;
    })
    (execBindWith "XF86AudioMute" "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle" {
      locked = true;
      repeating = true;
    })
    (execBindWith "XF86AudioPrev" "dms ipc call mpris previous" {
      locked = true;
      repeating = true;
    })
    (execBindWith "XF86AudioPlay" "dms ipc call mpris playPause" {
      locked = true;
      repeating = true;
    })
    (execBindWith "XF86AudioNext" "dms ipc call mpris next" {
      locked = true;
      repeating = true;
    })
  ];
  repeatBinds = [
    (bindWith (modKey "CTRL + h") (resizeWindow (-30) 0) {repeating = true;})
    (bindWith (modKey "CTRL + l") (resizeWindow 30 0) {repeating = true;})
    (bindWith (modKey "CTRL + k") (resizeWindow 30 30) {repeating = true;})
    (bindWith (modKey "CTRL + j") (resizeWindow (-30) (-30)) {repeating = true;})
    (bindWith (modKey "CTRL + Left") (resizeWindow (-60) 0) {repeating = true;})
    (bindWith (modKey "CTRL + Right") (resizeWindow 60 0) {repeating = true;})
    (bindWith (modKey "CTRL + Up") (resizeWindow 60 60) {repeating = true;})
    (bindWith (modKey "CTRL + Down") (resizeWindow (-60) (-60)) {repeating = true;})
    (bindWith (modKey "ALT + h") (moveWindowPosition (-30) 0) {repeating = true;})
    (bindWith (modKey "ALT + l") (moveWindowPosition 30 0) {repeating = true;})
    (bindWith (modKey "ALT + k") (moveWindowPosition 0 (-30)) {repeating = true;})
    (bindWith (modKey "ALT + j") (moveWindowPosition 0 30) {repeating = true;})
    (bindWith (modKey "ALT + Left") (moveWindowPosition (-60) 0) {repeating = true;})
    (bindWith (modKey "ALT + Right") (moveWindowPosition 60 0) {repeating = true;})
    (bindWith (modKey "ALT + Up") (moveWindowPosition 0 (-60)) {repeating = true;})
    (bindWith (modKey "ALT + Down") (moveWindowPosition 0 60) {repeating = true;})
  ];
  mouseBinds = [
    (bind (modKey "mouse:272") (lua "hl.dsp.window.drag()"))
    (bind (modKey "mouse:273") (lua "hl.dsp.window.resize()"))
  ];
  syncHyprlandDmsBorders = pkgs.writeShellScript "sync-hyprland-dms-borders" ''
    set -euo pipefail

    cache_home="''${XDG_CACHE_HOME:-$HOME/.cache}"
    state_home="''${XDG_STATE_HOME:-$HOME/.local/state}"
    colors="$cache_home/DankMaterialShell/dms-colors.json"
    session="$state_home/DankMaterialShell/session.json"
    [ -s "$colors" ] || exit 0

    mode="dark"
    if [ -s "$session" ] && ${pkgs.jq}/bin/jq -e '.isLightMode == true' "$session" >/dev/null 2>&1; then
      mode="light"
    fi

    read_color() {
      ${pkgs.jq}/bin/jq -er --arg mode "$mode" --arg key "$1" '
        .colors[$mode][$key]
        | strings
        | select(test("^#[0-9A-Fa-f]{6}$"))
        | ltrimstr("#")
      ' "$colors"
    }

    primary="$(read_color primary)"
    outline="$(read_color outline)"
    error="$(read_color error)"

    hyprctl=(${hyprland-pkg}/bin/hyprctl)
    if [ -z "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
      instance="$(${hyprland-pkg}/bin/hyprctl -j instances 2>/dev/null \
        | ${pkgs.jq}/bin/jq -er 'sort_by(.time) | last | .instance')"
      hyprctl+=(--instance "$instance")
    fi

    expression="hl.config({
      general = {
        col = {
          active_border = \"rgb($primary)\",
          inactive_border = \"rgb($outline)\",
        },
      },
      group = {
        col = {
          border_active = \"rgb($primary)\",
          border_inactive = \"rgb($outline)\",
          border_locked_active = \"rgb($error)\",
          border_locked_inactive = \"rgb($outline)\",
        },
        groupbar = {
          col = {
            active = \"rgb($primary)\",
            inactive = \"rgb($outline)\",
            locked_active = \"rgb($error)\",
            locked_inactive = \"rgb($outline)\",
          },
        },
      },
    })"

    "''${hyprctl[@]}" --quiet eval "$expression"
  '';
  # Dota 2 is an XWayland client, so it sees the XKB keysym for Caps Lock.
  # The declarative caps:escape_shifted_capslock option turns that into Escape
  # everywhere, and the cursor:hide_on_key_press / cursor:inactive_timeout
  # settings hide the cursor on keypress and after 5s idle, which breaks
  # cursor visibility while playing. While the dota2 window is focused this
  # service drops the caps option so the game receives a real Caps Lock key
  # and disables both cursor-hide settings (inactive_timeout = 0 = never),
  # then restores all declarative values on blur or exit.
  hyprlandDotaCaps = pkgs.writeShellScript "hyprland-dota-caps" ''
    set -uo pipefail

    normal_options="grp:win_space_toggle,caps:escape_shifted_capslock"
    dota_options="grp:win_space_toggle"
    dota_class="dota2"
    state="normal"
    hyprctl=(${hyprland-pkg}/bin/hyprctl)
    socket=""

    resolve_hyprctl() {
      hyprctl=(${hyprland-pkg}/bin/hyprctl)
      local instance="''${HYPRLAND_INSTANCE_SIGNATURE:-}"
      if [ -z "$instance" ]; then
        instance="$(${hyprland-pkg}/bin/hyprctl -j instances 2>/dev/null \
          | ${pkgs.jq}/bin/jq -er 'sort_by(.time) | last | .instance' 2>/dev/null)" || return 1
        hyprctl+=(--instance "$instance")
      fi
      socket="''${XDG_RUNTIME_DIR:-/run/user/$UID}/hypr/$instance/.socket2.sock"
    }

    apply_options() {
      "''${hyprctl[@]}" --quiet eval "hl.config({ input = { kb_options = '$1' }, cursor = { hide_on_key_press = $2, inactive_timeout = $3 } })" >/dev/null 2>&1
    }

    restore_normal() {
      if [ "$state" = "dota" ]; then
        apply_options "$normal_options" true 5 && state="normal"
      fi
    }

    sync_focus() {
      local class desired
      class="$("''${hyprctl[@]}" -j activewindow 2>/dev/null \
        | ${pkgs.jq}/bin/jq -r '.class // empty' 2>/dev/null)" || class=""
      if [ "$class" = "$dota_class" ]; then
        desired="dota"
      else
        desired="normal"
      fi
      [ "$desired" = "$state" ] && return 0
      if [ "$desired" = "dota" ]; then
        apply_options "$dota_options" false 0 && state="dota"
      else
        apply_options "$normal_options" true 5 && state="normal"
      fi
    }

    cleanup() {
      trap - EXIT TERM INT
      restore_normal
      exit 0
    }
    trap cleanup EXIT TERM INT

    while true; do
      resolve_hyprctl || { sleep 1; continue; }
      [ -S "$socket" ] || { sleep 1; continue; }

      # Querying current focus on each event (instead of trusting the event
      # payload) keeps the toggle correct when events are delivered late.
      sync_focus

      while IFS= read -r event; do
        case "$event" in
          activewindow\>\>*|activewindowv2\>\>*) sync_focus ;;
        esac
      done < <(${pkgs.socat}/bin/socat -u UNIX-CONNECT:"$socket" - 2>/dev/null)

      # The event socket closed (Hyprland restarting): restore, then reconnect.
      restore_normal
      sleep 1
    done
  '';
  dmsBlurNamespaces = lib.concatStringsSep "|" glass.dms.blurNamespaces;
in {
  config = {
    # Replace Hyprland's autogenerated first-launch config so Home Manager can
    # link the declarative one on images that have already booted once.
    # Also create empty DMS include files before Hyprland loads them.
    home.activation.ensureHyprlandConfigState = lib.hm.dag.entryBefore ["checkLinkTargets"] ''
      cfg="$HOME/.config/hypr/hyprland.conf"
      if [ -f "$cfg" ] && ${pkgs.gnugrep}/bin/grep -q "AUTOGENERATED HYPR CONFIG" "$cfg"; then
        rm -f "$cfg"
      fi

      mkdir -p "$HOME/.config/hypr/dms"
      for f in colors.lua cursor.lua layout.lua binds.lua binds-user.lua windowrules.lua; do
        [ -f "$HOME/.config/hypr/dms/$f" ] || touch "$HOME/.config/hypr/dms/$f"
      done
    '';

    home.packages = with pkgs; [
      hyprpolkitagent
      qt5.qtwayland
      qt6.qtwayland
    ];

    home.sessionVariables = {
      GTK_IM_MODULE = "ibus";
      QT_IM_MODULE = "ibus";
      XMODIFIERS = "@im=ibus";
    };

    systemd.user.services.hyprland-dms-border-sync = {
      Unit = {
        Description = "Sync Hyprland borders from the DMS palette";
        # A picker can publish many previews within systemd's default interval.
        StartLimitIntervalSec = 0;
        After = ["hyprland-session.target"];
        PartOf = ["hyprland-session.target"];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${syncHyprlandDmsBorders}";
      };
      Install = {
        WantedBy = ["hyprland-session.target"];
      };
    };

    systemd.user.paths.hyprland-dms-border-sync = {
      Unit = {
        Description = "Watch DMS palette for Hyprland border changes";
        After = ["hyprland-session.target"];
        PartOf = ["hyprland-session.target"];
      };
      Path = {
        # Watch the directory because DMS/skwd publish colors.json atomically via rename.
        PathChanged = ["%h/.cache/DankMaterialShell" "%h/.local/state/DankMaterialShell/session.json"];
        Unit = "hyprland-dms-border-sync.service";
      };
      Install = {
        WantedBy = ["hyprland-session.target"];
      };
    };

    systemd.user.services.hyprland-dota-caps = {
      Unit = {
        Description = "Give Dota 2 a real Caps Lock key and a persistent cursor while it is focused";
        After = ["hyprland-session.target"];
        PartOf = ["hyprland-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "${hyprlandDotaCaps}";
        Restart = "on-failure";
        RestartSec = "2";
      };
      Install = {
        WantedBy = ["hyprland-session.target"];
      };
    };

    systemd.user.services.ibus-daemon = {
      Unit = {
        Description = "IBus input method daemon";
        After = ["hyprland-session.target"];
        PartOf = ["hyprland-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.ibus}/bin/ibus-daemon --xim --replace --verbose";
        Restart = "on-failure";
        RestartSec = "2";
      };
      Install = {
        WantedBy = ["hyprland-session.target"];
      };
    };

    wayland.windowManager.hyprland = {
      enable = true;
      package = hyprlandLuaPkg;
      configType = "lua";
      systemd = {
        enable = true;
        variables = ["--all"];
      };

      settings = {
        mod = {
          _var = "SUPER";
        };

        env = [
          {_args = ["XCURSOR_SIZE" (toString config.home.pointerCursor.size)];}
          {_args = ["XCURSOR_THEME" config.home.pointerCursor.name];}
          {_args = ["GDK_BACKEND" "wayland,x11"];}
          {_args = ["QT_QPA_PLATFORM" "wayland;xcb"];}
          {_args = ["CLUTTER_BACKEND" "wayland"];}
          {_args = ["ANKI_WAYLAND" "1"];}
          {_args = ["MOZ_ENABLE_WAYLAND" "1"];}
          {_args = ["XDG_CURRENT_DESKTOP" "Hyprland"];}
          {_args = ["XDG_SESSION_TYPE" "wayland"];}
          {_args = ["XDG_SESSION_DESKTOP" "Hyprland"];}
        ];

        on = {
          _args = [
            "hyprland.start"
            (lua ''
              function()
                hl.exec_cmd(${builtins.toJSON "hyprctl setcursor ${config.home.pointerCursor.name} ${toString config.home.pointerCursor.size}"})
                hl.exec_cmd(${builtins.toJSON "${pkgs.hyprpolkitagent}/bin/hyprpolkitagent"})
                hl.exec_cmd("systemctl --user start transmission-daemon.service")
              end
            '')
          ];
        };

        config = {
          misc = {
            # Let a replacement locker recover a locked session after a crash.
            allow_session_lock_restore = true;
            disable_hyprland_logo = true;
            disable_splash_rendering = true;
            force_default_wallpaper = 0;
            enable_anr_dialog = false;
            anr_missed_pings = 20;
            # Keep delayed GUI launches on the workspace where they were invoked.
            # Electron apps can take longer than Hyprland's 10s default token lifetime.
            initial_workspace_tracking = 1;
            initial_workspace_token_timeout = 60;
            # Solid black background before wallpaper loads - avoids the
            # default grey/teal flash during login transition.
            background_color = "rgb(000000)";
          };

          ecosystem = {
            no_update_news = true;
            no_donation_nag = true;
          };

          debug = {
            # Suppress the wall of debug text visible on the TTY during startup
            disable_logs = true;
            enable_stdout_logs = false;
            disable_time = true;
          };

          input = {
            kb_layout = "us,gr";
            kb_variant = "altgr-intl,simple";
            kb_options = "grp:win_space_toggle,caps:escape_shifted_capslock";
            resolve_binds_by_sym = false;
          };

          # Nvidia hardware cursors can bypass hide-on-keypress/inactivity behavior.
          # Force software cursors so Hyprland/DMS cursor-hide works consistently.
          cursor = {
            no_hardware_cursors = true;
            hide_on_key_press = true;
            inactive_timeout = 5;
          };

          general = {
            gaps_in = 5;
            gaps_out = 10;
            border_size = 2;
            layout = "dwindle";
            # Border colours are updated live from DMS's wallpaper palette without a config reload.
          };

          group = {
            auto_group = true;
            insert_after_current = true;
            focus_removed_window = true;
            drag_into_group = 2;

            groupbar = {
              enabled = true;
              height = 18;
              font_size = 10;
              render_titles = true;
              scrolling = true;
              keep_upper_gap = true;
            };
          };

          decoration = {
            rounding = 12;
            active_opacity = 1.0;
            inactive_opacity = 1.0;

            dim_inactive = true;
            dim_strength = 0.20;
            blur = {
              enabled = true;
              size = glass.hyprland.blur.size;
              passes = glass.hyprland.blur.passes;
              noise = glass.hyprland.blur.noise;
              contrast = glass.hyprland.blur.contrast;
              ignore_opacity = glass.hyprland.blur.ignoreOpacity;
              xray = glass.hyprland.blur.xray;
              new_optimizations = glass.hyprland.blur.newOptimizations;
              popups = glass.hyprland.blur.popups;
              popups_ignorealpha = glass.hyprland.blur.popupsIgnoreAlpha;
            };
            shadow = {
              enabled = true;
              range = 10;
              render_power = 2;
              color = "rgba(0f1116aa)";
            };
          };

          animations = {
            enabled = true;
          };
        };

        curve = {
          _args = [
            "myBezier"
            {
              type = "bezier";
              points = [
                [0.05 0.9]
                [0.1 1.05]
              ];
            }
          ];
        };

        animation = [
          {
            leaf = "windows";
            enabled = true;
            speed = 7;
            bezier = "myBezier";
          }
          {
            leaf = "windowsOut";
            enabled = true;
            speed = 7;
            bezier = "default";
            style = "popin 80%";
          }
          {
            leaf = "border";
            enabled = true;
            speed = 10;
            bezier = "default";
          }
          {
            leaf = "fade";
            enabled = true;
            speed = 7;
            bezier = "default";
          }
          {
            leaf = "workspaces";
            enabled = true;
            speed = 6;
            bezier = "default";
          }
        ];

        bind =
          [
            # --- System & Apps ---
            (execBind (modKey "Return") "ghostty")
            (execBind (modKey "KP_Enter") "ghostty")
            (execBind (modKey "b") "brave")
            (bind (modKey "x") (lua "hl.dsp.window.close()"))
            (execBind (modKey "SHIFT + x") "hypr-quit-active")
            (execBind (modKey "m") "spotify")
            (execBind (modKey "e") "dfiles show")
            (bind (modKey "v") (lua ''hl.dsp.window.float({ action = "toggle" })''))
            (bind (modKey "f") (fullscreen "fullscreen"))
            (bind (modKey "SHIFT + f") (fullscreen "maximized"))
            (execBind (modKey "d") "dms ipc call spotlight toggle")
            (execBind (modKey "n") "dms ipc call notepad toggle")
            (execBind (modKey "y") "dms ipc call clipboard toggle")
            (bind (modKey "p") (lua "hl.dsp.window.pseudo()"))
            (bind (modKey "backslash") (lua ''hl.dsp.layout("togglesplit")''))
            (bind (modKey "g") (lua "hl.dsp.group.toggle()"))
            (bind (modKey "bracketright") (lua "hl.dsp.group.next()"))
            (bind (modKey "bracketleft") (lua "hl.dsp.group.prev()"))
            (bind (modKey "SHIFT + g") (lua ''hl.dsp.window.move({ out_of_group = true })''))
            (bind (modKey "CTRL + g") (lua ''hl.dsp.group.lock({ action = "toggle" })''))
            (bind (modKey "ALT + g") (lua ''hl.dsp.group.lock({ all = true, action = "toggle" })''))
            (bind (modKey "CTRL + Tab") (lua ''hl.dsp.group.move_window({ forward = true })''))
            (bind (modKey "CTRL + SHIFT + Tab") (lua ''hl.dsp.group.move_window({ forward = false })''))

            # --- Navigation ---
            (bind (modKey "Tab") (cycleWindow true))
            (bind (modKey "SHIFT + Tab") (cycleWindow false))
            (bind (modKey "h") (focusDirection "left"))
            (bind (modKey "l") (focusDirection "right"))
            (bind (modKey "k") (focusDirection "up"))
            (bind (modKey "j") (focusDirection "down"))
            (bind (modKey "Left") (focusDirection "left"))
            (bind (modKey "Right") (focusDirection "right"))
            (bind (modKey "Up") (focusDirection "up"))
            (bind (modKey "Down") (focusDirection "down"))

            # --- Window Movement ---
            (bind (modKey "SHIFT + h") (moveWindowOrGroupDirection "left"))
            (bind (modKey "SHIFT + l") (moveWindowOrGroupDirection "right"))
            (bind (modKey "SHIFT + k") (moveWindowOrGroupDirection "up"))
            (bind (modKey "SHIFT + j") (moveWindowOrGroupDirection "down"))
            (bind (modKey "SHIFT + Left") (moveWindowMonitor "l"))
            (bind (modKey "SHIFT + Right") (moveWindowMonitor "r"))
          ]
          ++ workspaceBinds
          ++ [
            # --- Special Workspaces ---
            (bind (modKey "minus") (toggleSpecialWorkspace ""))
            (bind (modKey "SHIFT + minus") (moveToWorkspace "special" true))
            (bind (modKey "CTRL + minus") (moveToWorkspace "special" false))
            (bind (modKey "grave") (toggleSpecialWorkspace "music"))
            (bind (modKey "SHIFT + grave") (moveToWorkspace "special:music" true))
            (bind (modKey "CTRL + grave") (moveToWorkspace "special:music" false))

            # --- Screenshots (image to clipboard) ---
            (execBind "Print" "dms screenshot region --dir ~/pictures/screenshots")
            (execBind "CONTROL + Print" "dms screenshot window --dir ~/pictures/screenshots")
            (execBind "ALT + Print" "dms screenshot full --dir ~/pictures/screenshots")

            # --- Screenshots (file path to clipboard) ---
            (execBind "SHIFT + Print" "screenshot-path-copy region")
            (execBind "CONTROL + SHIFT + Print" "screenshot-path-copy window")
            (execBind "ALT + SHIFT + Print" "screenshot-path-copy full")

            # --- Screen Recording ---
            (execBind (modKey "r") "gpu-screen-recorder-gtk")
            (execBind (modKey "SHIFT + r") "gsr-record stop")

            # --- DMS IPC Controls ---
            (execBind (modKey "c") "dms ipc call control-center toggle")
            (execBind (modKey "a") "dms ipc call notifications toggle")
            (execBind (modKey "SHIFT + a") "dms ipc call notifications clearAll; dms ipc call notifications clearHistory")
            (execBind (modKey "BackSpace") "dms ipc call notifications dismissAllPopups")
            (execBind (modKey "o") "dms ipc call hypr toggleOverview")
            (execBind (modKey "Escape") "dms ipc call lock lock")
            (execBind (modKey "s") "dms ipc call settings toggle")
            (execBind (modKey "q") "dms ipc call powermenu toggle")
            (execBind (modKey "w") "skwd-wall-v2")
            (execBind (modKey "SHIFT + w") "dms ipc call dash toggle wallpaper")
            (execBind (modKey "SHIFT + o") "dms ipc call dash toggle overview")
            (execBind (modKey "SHIFT + m") "dms ipc call dash toggle media")
            (execBind (modKey "ALT + w") "dms ipc call dash toggle weather")
          ]
          ++ mediaBinds
          ++ repeatBinds
          ++ mouseBinds;

        window_rule = [
          {
            name = "media-opaque";
            match.class = "^(mpv|vlc|imv|feh)$";
            opacity = "1.0 override";
          }
          {
            name = "pip-opaque";
            match.title = "^(Picture-in-Picture)$";
            opacity = "1.0 override";
          }
          # Keep real fullscreen windows at full brightness even when unfocused.
          {
            name = "fullscreen-internal-no-dim";
            match.fullscreen_state_internal = 2;
            no_dim = true;
          }
          {
            name = "fullscreen-client-no-dim";
            match.fullscreen_state_internal = 3;
            no_dim = true;
          }
          {
            name = "vesktop-opaque";
            match.class = "^(vesktop)$";
            opacity = "1.0 override";
          }
          {
            name = "ghostty-native-glass";
            match.class = "^(com\\.mitchellh\\.ghostty)$";
            opacity = "1.0 override";
          }
          {
            name = "dux-files-native-glass";
            match.class = "^(dev\\.duxlabs\\.files)$";
            opacity = "1.0 override";
          }
          # XWayland menus include transparent padding that bypasses popup alpha clipping.
          # Native Wayland glass surfaces keep the shared blur profile.
          {
            name = "xwayland-no-blur";
            match.xwayland = true;
            no_blur = true;
          }
          # Center credential/auth dialogs so they don't spawn between monitors
          {
            name = "auth-dialogs";
            match.class = "^(pinentry|pinentry-gtk-2|pinentry-gnome3|ssh-askpass|git-askpass)$";
            float = true;
            center = true;
            size = "400 200";
          }
          {
            name = "pearpass-no-blur";
            match.class = "^(pear-runtime)$";
            no_blur = true;
          }
        ];

        layer_rule = [
          {
            name = "dms-blur";
            match.namespace = "^dms:(${dmsBlurNamespaces})$";
            blur = true;
          }
          {
            name = "dms-ignore-alpha";
            match.namespace = "^dms:(${dmsBlurNamespaces})$";
            ignore_alpha = glass.dms.layerIgnoreAlpha;
          }
          {
            name = "wallpaper-selector-blur";
            match.namespace = "^wallpaper-selector-parallel$";
            blur = true;
          }
          {
            name = "wallpaper-selector-ignore-alpha";
            match.namespace = "^wallpaper-selector-parallel$";
            ignore_alpha = 0.2;
          }
        ];
      };

      extraConfig = ''
        local hm_xdg_config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
        package.path = hm_xdg_config_home .. "/hypr/?.lua;" .. hm_xdg_config_home .. "/hypr/?/init.lua;" .. package.path

        local function require_optional(module)
          local ok, err = pcall(require, module)
          if not ok then
            print("failed to load " .. module .. ": " .. tostring(err))
          end
        end

        -- Flat acceleration for the Logitech wireless mouse so cursor distance
        -- tracks hand distance. Touchpads keep the libinput adaptive default.
        hl.device({
          name = "logitech-usb-receiver",
          accel_profile = "flat",
        })

        require_optional("dms.cursor")
        require_optional("dms.layout")
        require_optional("dms.outputs")
        require_optional("dms.binds")
        require_optional("dms.binds-user")
        require_optional("dms.windowrules")
      '';
    };
  };
}

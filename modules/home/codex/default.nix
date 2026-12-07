{
  lib,
  pkgs,
  inputs,
  ...
}: let
  codexVersion = lib.removeSuffix "\n" (builtins.readFile ./version.txt);
  codexAlsa = pkgs.runCommand "codex-voice-alsa" {} ''
    mkdir -p "$out"
    # Upstream embeds ALSA without NixOS's libs.native/libs.32Bit extension.
    cat > "$out/pipewire-native.conf" <<'EOF'
    pcm_type.!pipewire {
      lib "${pkgs.pipewire}/lib/alsa-lib/libasound_module_pcm_pipewire.so"
    }
    ctl_type.!pipewire {
      lib "${pkgs.pipewire}/lib/alsa-lib/libasound_module_ctl_pipewire.so"
    }
    EOF
    # Load native overrides after system fragments and before personal settings.
    substitute ${pkgs.alsa-lib}/share/alsa/alsa.conf "$out/alsa.conf" \
      --replace-fail '"/etc/alsa/conf.d"' "\"/etc/alsa/conf.d\" \"$out/pipewire-native.conf\""
  '';
  codexUpstream = pkgs.stdenvNoCC.mkDerivation {
    pname = "codex-cli";
    version = codexVersion;
    src = pkgs.fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${codexVersion}/codex-package-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-w1TQhxRSFUnxt/aN4AwezqsWcu9iH0IegDugVqelEBM=";
    };
    dontUnpack = true;
    nativeBuildInputs = [pkgs.patchelf pkgs.python3];
    installPhase = ''
      mkdir -p "$out"
      tar -xzf "$src" -C "$out"
      test -f "$out/codex-package.json"
      test -x "$out/bin/codex"
      test -x "$out/bin/codex-code-mode-host"
      test -x "$out/codex-path/rg"
      test -x "$out/codex-resources/bwrap"
      voice_bin="$out/codex-resources/voice/bin"
      mv "$voice_bin/codex-voice-host" "$voice_bin/codex-voice-host.real"
      patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} "$voice_bin/codex-voice-host.real"
      # The parent filters ALSA variables. Adapt its physical helper entrypoint
      # so this also works after Codex copies the package into its managed daemon.
      cat > "$voice_bin/codex-voice-host" <<'EOF'
      #!${pkgs.bash}/bin/bash
      export ALSA_CONFIG_PATH=${codexAlsa}/alsa.conf
      export ALSA_CONFIG_DIR=${pkgs.alsa-lib}/share/alsa
      voice_bin="''${BASH_SOURCE[0]%/*}"
      exec "$voice_bin/codex-voice-host.real" "$@"
      EOF
      chmod +x "$voice_bin/codex-voice-host"
      python3 - "$out/codex-resources/voice" <<'PY'
      import hashlib
      import json
      from pathlib import Path
      import sys

      voice = Path(sys.argv[1])
      path = voice / "manifest.json"
      manifest = json.loads(path.read_text())
      for name in ("codex-voice-host", "codex-voice-host.real"):
          manifest["sha256"][f"codex-resources/voice/bin/{name}"] = hashlib.sha256((voice / "bin" / name).read_bytes()).hexdigest()
      path.write_text(json.dumps(manifest, indent=2) + "\n")
      PY
    '';
    meta = with lib; {
      description = "OpenAI Codex CLI";
      homepage = "https://github.com/openai/codex";
      license = licenses.asl20;
      mainProgram = "codex";
      platforms = ["x86_64-linux"];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
    };
  };
  codexCli = pkgs.symlinkJoin {
    name = "codex-cli-wrapped";
    paths = [codexUpstream];
    postBuild = ''
      rm -f "$out/bin/codex"
      cat > "$out/bin/codex" <<'EOF'
      #!${pkgs.bash}/bin/bash
      # Start Codex from a clean shell instead of inheriting repo dev-shell state.
      if [[ -n "''${DIRENV_DIFF:-}" || -n "''${DIRENV_DIR:-}" ]]; then
        original_pwd="$PWD"
        if ! cd "$HOME"; then
          echo "failed to switch to \$HOME while unloading direnv state" >&2
          exit 1
        fi
        if ! direnv_exports="$(${pkgs.direnv}/bin/direnv export bash 2>/dev/null)"; then
          echo "failed to unload inherited direnv state before starting codex" >&2
          exit 1
        fi
        eval "$direnv_exports"
        if ! cd "$original_pwd"; then
          echo "failed to restore working directory after unloading direnv state" >&2
          exit 1
        fi
      fi

      # An explicit CA bundle selects Codex's Rustls HTTP client. Preserve custom
      # trust bundles and use packaged roots when the system bundle is unavailable.
      if [[ -z "''${CODEX_CA_CERTIFICATE:-}" && -z "''${SSL_CERT_FILE:-}" ]]; then
        if [[ -r /etc/ssl/certs/ca-certificates.crt ]]; then
          export CODEX_CA_CERTIFICATE=/etc/ssl/certs/ca-certificates.crt
        else
          export CODEX_CA_CERTIFICATE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
        fi
      fi

      exec ${pkgs.python3}/bin/python3 -B ${./launch.py} ${codexUpstream}/bin/codex ${./.} "$@"
      EOF
      chmod +x "$out/bin/codex"
    '';
  };
  pinchtabVersion = "0.15.2";
  svelteMcpVersion = (builtins.fromJSON (builtins.readFile "${inputs.svelte-skills}/packages/mcp-stdio/package.json")).version;
  marketingSkillDescriptions = {
    ai-seo = "Improve how AI answer engines find, cite, and recommend a site: AI visibility checks, citation patterns, extractable content, and AI crawler access.";
    copywriting = "Write or edit marketing copy while preserving the brand voice, substantiating claims, and matching the requested scope.";
    cro = "Review marketing and storefront pages for conversion friction, clarity, trust, and evidence-backed experiment hypotheses.";
    product-marketing = "Create or update shared product marketing context, audience, positioning, brand voice, objections, and verified learnings.";
    schema = "Audit or implement search-engine structured data and JSON-LD, validate rendered markup, and check eligibility for rich results.";
    seo-audit = "Audit search visibility, crawlability, indexing, metadata, site architecture, content, and technical SEO using available evidence.";
  };
  # Fetch only the selected skills and their bundled references, not the tool registry or installers.
  marketingSkillsSource = pkgs.fetchgit {
    url = "https://github.com/coreyhaines31/marketingskills.git";
    rev = "2bf95edb4ebd37198ab7fd18b99ba95c2145ec64";
    hash = "sha256-ALG4lZD9ubCzfyqzYHE/i2MH9/pDwsOC0yHCNhnQ7cs=";
    fetchSubmodules = false;
    nonConeMode = true;
    sparseCheckout = ["/LICENSE"] ++ map (name: "/skills/${name}/") (builtins.attrNames marketingSkillDescriptions);
  };
  skillDir = source: {
    inherit source;
    force = true;
  };
  sanitizeSkill = skillName: description: source:
    pkgs.runCommand "codex-skill-${skillName}" {} ''
            cp -r ${source} "$out"
            chmod -R u+w "$out"
            if [ ! -f "$out/SKILL.md" ] && [ -f "$out/SKILL.src.md" ]; then
              cp "$out/SKILL.src.md" "$out/SKILL.md"
            fi
            ${lib.optionalString (builtins.hasAttr skillName marketingSkillDescriptions) ''cp ${marketingSkillsSource}/LICENSE "$out/LICENSE"''}
            ${pkgs.python3}/bin/python3 - "$out/SKILL.md" ${lib.escapeShellArg skillName} ${lib.escapeShellArg description} <<'PY'
      from pathlib import Path
      import json
      import re
      import sys

      path = Path(sys.argv[1])
      skill_name = sys.argv[2]
      description = sys.argv[3]
      text = path.read_text()
      if not text.startswith("---"):
          path.write_text(text)
          raise SystemExit

      end = text.find("\n---", 3)
      if end == -1:
          path.write_text(text)
          raise SystemExit

      frontmatter = text[4:end].splitlines()
      body = text[end + 4:]
      if skill_name == "code-review":
          body = body.replace(
              "The issue tracker should have been provided to you. If not, tell the user to run `/setup-matt-pocock-skills`.",
              "Issue-tracker configuration is optional. Discover specs from the user, commits, and repository files; if none is available, continue with the Standards axis and report that the Spec axis was unavailable.",
          )
          body = body.replace(
              "fetched via the workflow in the tracker doc.",
              "fetched when a configured tracker integration is available.",
          )
      if skill_name == "tdd":
          body = body.replace(
              'call the Skill tool with "codebase-design" for the vocabulary.',
              'read the installed `codebase-design` skill for the vocabulary.',
          )
      if skill_name == "svelte-code-writer":
          body = body.replace("npx @sveltejs/mcp", "npx --yes @sveltejs/mcp@${svelteMcpVersion}")
          body = body.replace('"$state,$derived,$effect"', "'$state,$derived,$effect'")
          body = body.replace("# Analyze inline code (escape $ as \\$)", "# Single quotes preserve rune names without shell expansion")
          body = body.replace("let count = \\$state(0)", "let count = $state(0)")
          body = body.replace(
              "escape the `$` character as `\\$` to prevent shell variable substitution.",
              "use single quotes around inline code or documentation section names to prevent shell variable substitution. Do not backslash-escape `$` inside single quotes. Prefer passing a file path when analyzing a component.",
          )
      if skill_name == "cloudflare":
          # Optional sibling skills are not installed with this focused catalog.
          body = re.sub(
              r"\]\(\.\./([^\)]+)\)",
              r"](https://github.com/cloudflare/skills/blob/${inputs.cloudflare-skills.rev}/skills/\1)",
              body,
          )
      if skill_name == "browser-automation":
          # The skill tracks upstream fixes; CLI examples target the packaged stable release.
          body = body.replace('`--timeout-ms <ms>`', '`--timeout <ms>`')
          for command in ("console", "errors"):
              body = body.replace(
                  f"pinchtab {command} [--clear] [--json]",
                  f"pinchtab {command} [--clear]",
              )
          body = re.sub(
              r"^- A click that navigates \*\*succeeds\*\*.*\n- `--wait-nav` is not permission to navigate.*$",
              "- `click --wait-nav` waits for navigation to settle. The packaged stable release may report `Error 409: unexpected page navigation`. Confirm the landed page with a fresh `snap` or `text` before retrying; navigation invalidates the old refs.",
              body,
              flags=re.MULTILINE,
          )
      out = []
      skip_description_continuation = False
      wrote_description = False

      for line in frontmatter:
          is_key = re.match(r"^[A-Za-z0-9_-]+:", line) is not None
          if skip_description_continuation and not is_key:
              continue
          skip_description_continuation = False

          if line.startswith("name:"):
              out.append(f"name: {skill_name}")
          elif line.startswith("description:"):
              out.append(f"description: {json.dumps(description)}")
              wrote_description = True
              skip_description_continuation = True
          else:
              out.append(line)

      if not wrote_description:
          insert_at = 1 if out and out[0].startswith("name:") else 0
          out.insert(insert_at, f"description: {json.dumps(description)}")

      path.write_text("---\n" + "\n".join(out) + "\n---" + body)
      PY
    '';
  mkSkill = name: source: description: {
    inherit name source description;
  };
  sanitizedDeclarativeSkills =
    map (skill: {
      inherit (skill) name description;
      package = sanitizeSkill skill.name skill.description skill.source;
    })
    checkedDeclarativeSkills;
  skillHomeFile = skill: {
    name = ".agents/skills/${skill.name}";
    value = skillDir skill.package;
  };
  skillConfig = skill: ''
    [[skills.config]]
    path = "/home/stefan/.agents/skills/${skill.name}"
    enabled = true
  '';
  pinchtab = pkgs.stdenvNoCC.mkDerivation {
    pname = "pinchtab";
    version = pinchtabVersion;
    nativeBuildInputs = [pkgs.autoPatchelfHook];
    buildInputs = [pkgs.glibc];
    src = pkgs.fetchurl {
      url = "https://github.com/pinchtab/pinchtab/releases/download/v${pinchtabVersion}/pinchtab-linux-amd64";
      hash = "sha256-C7T5ehyS+UvNut/8OdxphaR1fIineHa7y0IUIZHoIC0=";
    };
    dontUnpack = true;
    installPhase = ''
      install -Dm755 "$src" "$out/bin/pinchtab"
    '';
    meta = {
      description = "Browser automation CLI for AI agents";
      homepage = "https://github.com/pinchtab/pinchtab";
      license = pkgs.lib.licenses.mit;
      mainProgram = "pinchtab";
      platforms = ["x86_64-linux"];
    };
  };
  pinchtabConfigSeed = pkgs.writeText "pinchtab-config.json" (builtins.toJSON {
    configVersion = "0.8.0";
    server = {
      port = "";
      bind = "";
      token = "";
      stateDir = "/home/stefan/.pinchtab";
    };
    browsers.default = "chrome";
    browser = {
      version = "";
      binary = "${pkgs.brave}/bin/brave";
      extraFlags = "";
      extensionPaths = [];
    };
    instanceDefaults = {
      mode = "headless";
      noRestore = false;
      timezone = "";
      blockImages = null;
      blockMedia = null;
      blockAds = null;
      maxTabs = 20;
      maxParallelTabs = null;
      userAgent = "";
      noAnimations = null;
      stealthLevel = "light";
      tabEvictionPolicy = "close_lru";
    };
    security = {
      allowEvaluate = false;
      allowMacro = false;
      allowScreencast = false;
      allowDownload = false;
      downloadAllowedDomains = [];
      downloadMaxBytes = null;
      allowUpload = false;
      allowClipboard = false;
      allowCookies = false;
      allowStateExport = false;
      allowNetworkIntercept = false;
      allowFileScheme = false;
      uploadMaxRequestBytes = null;
      uploadMaxFiles = null;
      uploadMaxFileBytes = null;
      uploadMaxTotalBytes = null;
      maxRedirects = null;
      trustedProxyCIDRs = [];
      attach = {
        enabled = null;
        allowHosts = [];
        allowSchemes = [];
      };
      idpi = {
        enabled = true;
        allowedDomains = [];
        strictMode = false;
        scanContent = true;
        wrapContent = true;
        customPatterns = [];
        scanTimeoutSec = 0;
        shieldThreshold = 0;
      };
    };
    profiles = {
      baseDir = "/home/stefan/.pinchtab/profiles";
      defaultProfile = "default";
    };
    multiInstance = {
      strategy = "always-on";
      allocationPolicy = "fcfs";
      instancePortStart = null;
      instancePortEnd = null;
      restart = {
        maxRestarts = null;
        initBackoffSec = null;
        maxBackoffSec = null;
        stableAfterSec = null;
      };
    };
    timeouts = {
      actionSec = 0;
      navigateSec = 0;
      shutdownSec = 0;
      waitNavMs = 0;
    };
    scheduler = {
      enabled = null;
      strategy = "";
      maxQueueSize = null;
      maxPerAgent = null;
      maxInflight = null;
      maxPerAgentInflight = null;
      resultTTLSec = null;
      workerCount = null;
    };
    observability = {
      activity = {
        enabled = null;
        sessionIdleSec = null;
        retentionDays = null;
      };
    };
  });
  staticAnalysisSkill = pkgs.runCommand "codex-static-analysis-skill" {} ''
    mkdir -p "$out/references"
    cp ${./skills/static-analysis/SKILL.md} "$out/SKILL.md"
    ln -s ${inputs.trailofbits-skills}/plugins/static-analysis/README.md "$out/references/README.md"
    ln -s ${inputs.trailofbits-skills}/plugins/static-analysis/skills/codeql "$out/references/codeql"
    ln -s ${inputs.trailofbits-skills}/plugins/static-analysis/skills/semgrep "$out/references/semgrep"
    ln -s ${inputs.trailofbits-skills}/plugins/static-analysis/skills/sarif-parsing "$out/references/sarif-parsing"
  '';
  visualExplainerSkill = pkgs.runCommand "codex-visual-explainer-skill" {} ''
        workdir="$(mktemp -d)"
        cp -r ${inputs.visual-explainer}/plugins/visual-explainer/. "$workdir/"
        chmod -R u+w "$workdir"
        ${pkgs.python3}/bin/python3 - <<'PY' "$workdir"
    from pathlib import Path
    import sys

    root = Path(sys.argv[1])
    replacements = {
        "~/.agent/diagrams": "~/.codex/diagrams",
        "~/.copilot/diagrams": "~/.codex/diagrams",
    }

    for path in root.rglob("*"):
        if not path.is_file():
            continue
        try:
            text = path.read_text()
        except UnicodeDecodeError:
            continue
        for old, new in replacements.items():
            text = text.replace(old, new)
        path.write_text(text)
    PY
        mkdir -p "$out"
        cp -r "$workdir"/. "$out/"
  '';
  impeccableSource = "${inputs.impeccable}/.agents/skills/impeccable";
  impeccableEngineVersion = lib.strings.trim (builtins.readFile "${impeccableSource}/scripts/VERSION");
  impeccableEngine = pkgs.fetchurl {
    url = "https://github.com/pbakaus/impeccable/releases/download/engine-v${impeccableEngineVersion}/impeccable-linux-x64";
    hash = "sha256-G+P8+/kgXI5qrnbI5KC8irLNbBPchLwJ/aUMgxKrbmM=";
  };
  impeccableSkill = pkgs.runCommand "impeccable-skill-with-engine-${impeccableEngineVersion}" {} ''
    cp -r ${impeccableSource} "$out"
    chmod -R u+w "$out"
    install -Dm755 ${impeccableEngine} "$out/scripts/bin/linux-x64/impeccable"
    test "$(IMPECCABLE_LAUNCHER_PROBE=1 "$out/scripts/impeccable" engine-probe)" = "impeccable-engine ${impeccableEngineVersion}"
  '';
  # measure.mjs only probes FHS and macOS/Windows browser paths. Fall back to the
  # unwrapped Brave binary: the Home Manager wrapper forces dark mode and the user
  # profile, which would skew measured colours, and the launcher scripts do not exec,
  # so killing them would leave Brave holding the DevTools pipes open.
  extractTasteSkill = pkgs.runCommand "extract-taste-skill" {} ''
    cp -r ${inputs.ibelick-skills}/skills/extract-taste "$out"
    chmod -R u+w "$out"
    substituteInPlace "$out/measure.mjs" \
      --replace-fail "    process.env.CHROME_PATH," "    process.env.CHROME_PATH, '${pkgs.brave}/opt/brave.com/brave/brave',"
    # The sibling create-canvas skill is not installed; point at the pinned upstream copy.
    substituteInPlace "$out/SKILL.md" \
      --replace-fail "](../create-canvas/SKILL.md)" "](https://github.com/ibelick/skills/blob/${inputs.ibelick-skills.rev}/skills/create-canvas/SKILL.md)"
  '';
  modernWebGuidance = import ./modern-web-guidance.nix {inherit pkgs;};
  declarativeSkills = [
    (mkSkill "visual-explainer" visualExplainerSkill "Generate visual diagrams and HTML explainers for architecture, plans, diffs, and complex tables.")
    (mkSkill "technical-debt" ./skills/technical-debt "Audit code health, quantify technical debt, and produce focused refactoring roadmaps.")
    (mkSkill "browser-automation" "${inputs.pinchtab-src}/plugins/grok/skills/pinchtab" "Control Chrome with PinchTab for web UI testing, scraping, form filling, and browser workflows.")
    (mkSkill "static-analysis" staticAnalysisSkill "Run scanner-backed security analysis with CodeQL, Semgrep, and SARIF interpretation.")
    (mkSkill "impeccable" impeccableSkill "Design, audit, and polish frontend interfaces, layouts, typography, motion, and UX details.")
    (mkSkill "extract-taste" extractTasteSkill "Turn a visual reference (website, image, video, or app) into a canvas of its taste in real code: palette, fonts, type scale, signature moment, and key elements to build from. Use when asked to extract or study a style, or to build in the style of something.")
    (mkSkill "modern-web-guidance" modernWebGuidance.skill "Consult local web-platform guides when choosing a browser API, native UI primitive, accessibility implementation, or compatibility fallback, or when asked to scan for legacy web patterns.")
    (mkSkill "svelte-core-bestpractices" "${inputs.svelte-skills}/tools/skills/svelte-core-bestpractices" "Apply official Svelte guidance when writing or reviewing components and modules: runes, reactivity, effects, props, events, context, styling, and modern component patterns.")
    (mkSkill "svelte-code-writer" "${inputs.svelte-skills}/tools/skills/svelte-code-writer" "Use the official Svelte CLI for documentation lookup and code analysis whenever creating, editing, or analyzing .svelte components and .svelte.ts or .svelte.js modules.")
    (mkSkill "cloudflare" "${inputs.cloudflare-skills}/skills/cloudflare" "Use official Cloudflare references to choose and implement products, maintain R2, CDN, caching, tunnels, networking and security, and troubleshoot Cloudflare-proxied sites.")
    (mkSkill "web-perf" "${inputs.cloudflare-skills}/skills/web-perf" "Audit and improve website loading, interaction performance, Core Web Vitals, rendering, and resource loading with browser measurements and source analysis.")
    (mkSkill "diagnose" "${inputs.mattpocock-skills}/skills/engineering/diagnosing-bugs" "Use a disciplined reproduce-minimize-hypothesize-instrument-fix loop for bugs and regressions.")
    (mkSkill "grilling" "${inputs.mattpocock-skills}/skills/productivity/grilling" "Grill users one decision at a time to stress-test plans and designs.")
    (mkSkill "domain-modeling" "${inputs.mattpocock-skills}/skills/engineering/domain-modeling" "Build and sharpen a project's domain vocabulary and architectural decisions.")
    (mkSkill "codebase-design" "${inputs.mattpocock-skills}/skills/engineering/codebase-design" "Design deep modules with small interfaces, clean seams, and testable implementations.")
    (mkSkill "code-review" "${inputs.mattpocock-skills}/skills/engineering/code-review" "Review changes against repository standards and the originating specification.")
    (mkSkill "tdd" "${inputs.mattpocock-skills}/skills/engineering/tdd" "Use red-green-refactor test-driven development for features and bug fixes.")
    (mkSkill "prototype" "${inputs.mattpocock-skills}/skills/engineering/prototype" "Build a throwaway prototype to validate data, state, or UI design choices.")
    (mkSkill "socratic-tutor" "${inputs.janestreet-skills}/socratic-tutor" "Structured Socratic tutoring for explicit requests to teach, quiz, or drill a topic to mastery. Uses diagnostic placement, skill levels, and spaced review. Not for one-off explanations.")
  ] ++ lib.mapAttrsToList (name: description: mkSkill name "${marketingSkillsSource}/skills/${name}" description) marketingSkillDescriptions;
  skillDependencies = {
    tdd = ["code-review"];
  };
  skillNames = map (skill: skill.name) declarativeSkills;
  unresolvedSkillDependencies = lib.concatLists (
    lib.mapAttrsToList (
      skillName: dependencies:
        lib.optional (!(builtins.elem skillName skillNames)) "${skillName} (declaring skill)"
        ++ map (dependency: "${skillName} -> ${dependency}") (
          builtins.filter (dependency: !(builtins.elem dependency skillNames)) dependencies
        )
    )
    skillDependencies
  );
  checkedDeclarativeSkills =
    if unresolvedSkillDependencies == []
    then declarativeSkills
    else throw "Codex skill catalog has unresolved workflow dependencies: ${builtins.concatStringsSep ", " unresolvedSkillDependencies}";
  skillHomeFiles = builtins.listToAttrs (map skillHomeFile sanitizedDeclarativeSkills);
  skillConfigToml = lib.concatMapStringsSep "\n" skillConfig sanitizedDeclarativeSkills;
  codexConfigPython = pkgs.python3.withPackages (ps: [ps.tomli-w]);
  context7Mcp = pkgs.writeShellScriptBin "context7-mcp" ''
    api_key="''${CONTEXT7_API_KEY:-}"
    if [ -z "$api_key" ] && [ -r "$HOME/.config/context7/api-key" ]; then
      api_key="$(${pkgs.coreutils}/bin/head -n 1 "$HOME/.config/context7/api-key")"
    fi

    if [ -n "$api_key" ]; then
      export CONTEXT7_API_KEY="$api_key"
    fi

    exec ${pkgs.nodejs}/bin/npx -y @upstash/context7-mcp
  '';
  # Shared endpoints and local launch commands; clients choose their own transport format.
  agentMcpServers = {
    context7.command = "${context7Mcp}/bin/context7-mcp";
    etsy.url = "https://mcp.api.etsycloud.com/mcp";
    linear.url = "https://mcp.linear.app/mcp";
    openaiDeveloperDocs.url = "https://developers.openai.com/mcp";
  };
  mcpConfigToml = lib.concatStringsSep "\n" (lib.mapAttrsToList (name: server:
    lib.concatStringsSep "\n" (["[mcp_servers.${name}]"] ++ lib.mapAttrsToList (key: value: "${key} = ${builtins.toJSON value}") server))
  agentMcpServers);
  codexConfigText = ''
    model = "gpt-6.2-sol"
    model_reasoning_effort = "medium"
    plan_mode_reasoning_effort = "xhigh"
    approval_policy = "on-request"
    approvals_reviewer = "auto_review"
    sandbox_mode = "workspace-write"
    cli_auth_credentials_store = "file"
    suppress_unstable_features_warning = true

    [realtime]
    voice = "vale"

    [tui]
    notifications = ["agent-turn-complete", "approval-requested"]
    notification_method = "bel"
    notification_condition = "always"
    vim_mode_default = true

    [projects."/home/stefan/system-manifest"]
    trust_level = "trusted"

    [agents]
    enabled = true
    default_subagent_model = "gpt-6.2-sol"
    default_subagent_reasoning_effort = "medium"

    [features]
    hooks = true
    goals = true
    plugins = true
    realtime_conversation = true
    remote_plugin = false

    ${skillConfigToml}

    ${mcpConfigToml}
  '';
  codexConfigSeed = pkgs.writeText "codex-config.toml" codexConfigText;
  codexConfigMerger = pkgs.writeTextFile {
    name = "merge-codex-config";
    destination = "/bin/merge-codex-config";
    executable = true;
    text = ''
      #!${codexConfigPython}/bin/python3
      ${builtins.readFile ./merge-config.py}
    '';
  };
in {
  imports = [./auto.nix];

  _module.args = {
    codexCliPackage = codexCli;
    pinchtabConfigSeed = pinchtabConfigSeed;
    agentSkills = sanitizedDeclarativeSkills;
    inherit agentMcpServers;
    context7McpPackage = context7Mcp;
  };

  home.packages = [
    pkgs.bubblewrap
    codexCli
    pinchtab
    modernWebGuidance.package
    pkgs.python3Packages."sarif-tools"
    (import ./semgrep.nix {inherit pkgs;})
  ];

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    GH_EDITOR = "nvim";
    NIXOS_OZONE_WL = "1";
  };

  programs.bash.initExtra = ''
    export EDITOR=nvim
    export VISUAL=nvim
  '';

  programs.gh = {
    settings = {
      editor = "nvim";
    };
  };

  home.file =
    skillHomeFiles
    // {
      ".codex/AGENTS.md".text = builtins.readFile ./instructions.md;
      ".codex/DELEGATION.md".text = builtins.readFile ./delegation.md;
      ".codex/diagrams/.keep".text = "";
    };

  home.activation.ensureWritableCodexDirectory = lib.hm.dag.entryBefore ["checkLinkTargets"] ''
    codex_dir="$HOME/.codex"
    if [ -L "$codex_dir" ]; then
      codex_target="$(readlink -f "$codex_dir" 2>/dev/null || true)"
      case "$codex_target" in
        "" | /nix/store/*)
          run rm -f "$codex_dir"
          ;;
      esac
    fi
    run mkdir -p "$codex_dir"
  '';

  home.activation.ensureWritableCodexConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run mkdir -p "$HOME/.codex"
    run ${codexConfigMerger}/bin/merge-codex-config ${codexConfigSeed} "$HOME/.codex/config.toml"
  '';

  # Native role loading refuses final-component symlinks, including Home Manager links.
  home.activation.ensureCodexAgents = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run ${pkgs.coreutils}/bin/install -d -m 700 "$HOME/.codex/agents"
    ${lib.concatMapStringsSep "\n" (name: ''
      run ${pkgs.coreutils}/bin/install -m 600 ${pkgs.writeText "codex-${name}.toml" (builtins.readFile (./agents + "/${name}.toml"))} "$HOME/.codex/agents/.${name}.toml.new"
      run ${pkgs.coreutils}/bin/mv -f "$HOME/.codex/agents/.${name}.toml.new" "$HOME/.codex/agents/${name}.toml"
    '') ["architect" "explorer" "plan-reviewer" "researcher" "security-reviewer" "worker"]}
  '';

  home.activation.ensurePinchTabConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
    pinchtab_dir="$HOME/.pinchtab"
    pinchtab_config="$pinchtab_dir/config.json"
    legacy_current_tab="$HOME/.local/state/pinchtab/current-tab"

    run mkdir -p "$pinchtab_dir"

    existing_token=""
    existing_profiles="null"
    if [ -f "$pinchtab_config" ]; then
      existing_token="$(${pkgs.jq}/bin/jq -r '.server.token // ""' "$pinchtab_config" 2>/dev/null || true)"
      existing_profiles="$(${pkgs.jq}/bin/jq -c '.profiles // null' "$pinchtab_config" 2>/dev/null || printf 'null')"
    fi

    tmp_file="$(mktemp)"
    cp ${pinchtabConfigSeed} "$tmp_file"
    if [ -n "$existing_token" ]; then
      tmp_patch="$(mktemp)"
      ${pkgs.jq}/bin/jq --arg token "$existing_token" '.server.token = $token' "$tmp_file" > "$tmp_patch"
      mv "$tmp_patch" "$tmp_file"
    fi
    if [ "$existing_profiles" != "null" ]; then
      tmp_patch="$(mktemp)"
      ${pkgs.jq}/bin/jq --argjson profiles "$existing_profiles" '.profiles = $profiles' "$tmp_file" > "$tmp_patch"
      mv "$tmp_patch" "$tmp_file"
    fi
    run install -m 600 "$tmp_file" "$pinchtab_config"
    rm -f "$tmp_file"

    if [ -f "$legacy_current_tab" ]; then
      current_tab="$(sed -n '1p' "$legacy_current_tab" 2>/dev/null || true)"
      case "$current_tab" in
        lite-*) run rm -f "$legacy_current_tab" ;;
      esac
    fi
  '';
}

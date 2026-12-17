{
  nodejs_24,
  fetchurl,
  stdenvNoCC,
  symlinkJoin,
}: let
  # Projects pin npm 12 through engines; nixpkgs Node 24 still bundles npm 11.
  npm = stdenvNoCC.mkDerivation {
    pname = "npm";
    version = "12.2.3";
    src = fetchurl {
      url = "https://registry.npmjs.org/npm/-/npm-12.2.3.tgz";
      hash = "sha256-+gcR3VE/oThrutOWKiksuBNGHLV97fB9brfv523/6Jc=";
    };
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/lib/node_modules/npm $out/bin
      cp -r . $out/lib/node_modules/npm/
      for command in npm npx; do
        substituteInPlace $out/lib/node_modules/npm/bin/$command-cli.js \
          --replace-fail '#!/usr/bin/env node' '#!${nodejs_24}/bin/node'
        ln -s $out/lib/node_modules/npm/bin/$command-cli.js $out/bin/$command
      done
    '';
  };
in
  symlinkJoin {
    name = "nodejs-${nodejs_24.version}-npm-${npm.version}";
    # The first path wins, so npm 12 replaces the bundled npm and npx commands.
    paths = [npm nodejs_24];
    inherit (nodejs_24) meta;
    passthru = {inherit (nodejs_24) version;};
  }

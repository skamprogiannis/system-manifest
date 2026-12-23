{ctx}: let
  inherit (ctx) pkgs;
in {
  desktop-dictation-unit =
    pkgs.runCommand "desktop-dictation-unit-check" {
      nativeBuildInputs = [pkgs.python313];
    } ''
      export PYTHONDONTWRITEBYTECODE=1
      mkdir source
      for file in client.py engine.py service.py test_client.py test_engine.py test_service.py; do
        cp ${../modules/home/desktop-dictation}/"$file" source/
      done
      python3 -m unittest discover -s source -p 'test_*.py' -v
      touch "$out"
    '';
}

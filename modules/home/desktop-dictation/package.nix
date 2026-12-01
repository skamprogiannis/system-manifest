{
  lib,
  runCommand,
  fetchurl,
  makeWrapper,
  python313,
  whisper-cpp,
  pipewire,
}: let
  whisperRevision = "5359861c739e955e79d9a303bcbc70fb988958b1";
  # Official model repository, pinned independently from the engine version.
  model = fetchurl {
    name = "ggml-base.en.bin";
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/${whisperRevision}/ggml-base.en.bin";
    hash = "sha256-oDd5yG3zMjB19eeWyyzlAp8A7Ihp7uP9+4l6/jbG0AI=";
  };
  # Dictation stays CPU-only so it never contends for the GPU.
  whisper = whisper-cpp.override {
    cudaSupport = false;
    rocmSupport = false;
    vulkanSupport = false;
  };
  engineEnvironment = {
    WHISPER_BIN = "${whisper}/bin/whisper-cli";
    WHISPER_MODEL = toString model;
    PW_RECORD_BIN = "${pipewire}/bin/pw-record";
    CUDA_VISIBLE_DEVICES = "";
    OMP_NUM_THREADS = "2";
    OPENBLAS_NUM_THREADS = "2";
    MKL_NUM_THREADS = "2";
    PYTHONDONTWRITEBYTECODE = "1";
    PYTHONUNBUFFERED = "1";
  };
  wrapperArguments = lib.concatStringsSep " " (lib.mapAttrsToList (name: value: "--set ${name} ${lib.escapeShellArg value}") engineEnvironment);
in
  runCommand "desktop-dictation-runtime-0.2" {
    nativeBuildInputs = [python313 makeWrapper];
    passthru = {
      inherit whisper model engineEnvironment;
      python = python313;
    };
  } ''
    mkdir -p "$out/lib" "$out/bin"
    cp ${./service.py} "$out/lib/service.py"
    cp ${./engine.py} "$out/lib/engine.py"
    python3 -m py_compile "$out"/lib/*.py
    rm -r "$out/lib/__pycache__"
    makeWrapper ${python313}/bin/python3 "$out/bin/desktop-dictation-service" \
      --add-flags "$out/lib/service.py" \
      ${wrapperArguments}
  ''

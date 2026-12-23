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
  # One thread per physical core of the desktop's 4-core CPU: base.en takes
  # about 1.7 s for 11 s of speech, against 2.5 s with two threads; using
  # hyperthreads as well is several times slower.
  threads = "4";
  engineEnvironment = {
    WHISPER_BIN = "${whisper}/bin/whisper-cli";
    WHISPER_MODEL = toString model;
    WHISPER_THREADS = threads;
    PW_RECORD_BIN = "${pipewire}/bin/pw-record";
    CUDA_VISIBLE_DEVICES = "";
    OMP_NUM_THREADS = threads;
    OPENBLAS_NUM_THREADS = threads;
    MKL_NUM_THREADS = threads;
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

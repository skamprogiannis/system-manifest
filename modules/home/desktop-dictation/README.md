# Desktop local dictation

Enabled with `system_manifest.desktopDictation.enable = true` in
`hosts/desktop/home-manager.nix`. It uses a CPU-only Whisper runtime
(`package.nix`) with the pinned `ggml-base.en` model and needs no GPU.

Hold `Super+T` to start an English recording and release it to transcribe
locally. The transcription is copied to the Wayland clipboard; it is not typed
into the focused application. Recordings stop automatically after 30 seconds.
If a release is missed (for example, Super released before T), the next press
finishes and transcribes the open recording. A quick tap transcribes nothing.

The `desktop-dictation` user service starts only while the key is held and stops
after the result is copied. It listens on `127.0.0.1:11437`, accepts only
requests carrying a per-start token from its private runtime directory, and
rejects browser origins. It writes no recording or plaintext transcription to a
persistent file or log.

`checks/desktop-dictation-unit.nix` runs the client and service tests;
`checks/desktop-dictation.nix` validates the packaged runtime and the service
unit.

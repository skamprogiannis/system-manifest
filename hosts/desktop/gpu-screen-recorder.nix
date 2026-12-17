{...}: {
  # The packaged NVIDIA driver now exposes the NVENC API that the stock
  # FFmpeg 9 backend needs, so only the tray icon path fix remains.
  nixpkgs.overlays = [
    (_: previous: {
      gpu-screen-recorder-gtk = previous.gpu-screen-recorder-gtk.overrideAttrs (old: {
        # Native tray icons must use Meson's install path instead of /usr/share.
        postPatch =
          (old.postPatch or "")
          + ''
            substituteInPlace src/main.cpp \
              --replace-fail '"/usr/share/icons/hicolor/32x32/status/' 'GSR_ICONS_PATH "/hicolor/32x32/status/'
          '';
      });
    })
  ];
}

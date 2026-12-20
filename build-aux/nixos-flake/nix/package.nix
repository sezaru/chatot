# chatot from the release's prebuilt tarball (chatot_<version>_linux-<arch>.tar.gz,
# made by build-aux/nixos-tarball.sh): the bare binary plus share/. autoPatchelf
# links the binary against this nixpkgs' GTK stack, and the wrapper is the one
# .nix/package.nix builds from source; keep the two in step.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook4,
  gtk4,
  libadwaita,
  glib,
  gobject-introspection,
  cairo,
  pango,
  harfbuzz,
  graphene,
  gdk-pixbuf,
  vulkan-loader,
  librsvg,
  webp-pixbuf-loader,
  runCommandLocal,
  adwaita-icon-theme,
  gst_all_1,
  ffmpeg,
  poppler-utils,
  whisper-cpp,
  xdg-utils,
  cantarell-fonts,
  jetbrains-mono,
  # nix/sources.json: { version, <system> = { url, hash }; }
  sources,
  # A local tarball instead of the release download, for testing (not `src`:
  # callPackage would fill that from nixpkgs' own `src` attribute).
  tarball ? null,
  # Audio file (anything GStreamer or ffmpeg decodes) that becomes the default
  # notification sound. Overriding it only rewraps the binary.
  notificationSound ? null,
}: let
  inherit (stdenv.hostPlatform) system;

  release =
    if sources.version or null == null
    then throw "chatot: nix/sources.json has no version yet; the release workflow writes it"
    else if tarball == null && !(sources ? ${system})
    then throw "chatot: the release has no build for ${system}"
    else sources;

  # GDK reads one GDK_PIXBUF_MODULE_FILE: gdk-pixbuf's own loaders plus SVG
  # (the app's mark) and WebP (stickers).
  pixbufLoaders =
    runCommandLocal "chatot-pixbuf-loaders.cache" {
      nativeBuildInputs = [gdk-pixbuf.dev];
    } ''
      gdk-pixbuf-query-loaders \
        ${gdk-pixbuf}/${gdk-pixbuf.moduleDir}/*.so \
        ${librsvg}/${gdk-pixbuf.moduleDir}/*.so \
        ${webp-pixbuf-loader}/${gdk-pixbuf.moduleDir}/*.so \
        > $out
    '';
in
  stdenv.mkDerivation {
    pname = "chatot";
    inherit (release) version;

    src =
      if tarball != null
      then tarball
      else fetchurl {inherit (release.${system}) url hash;};

    nativeBuildInputs = [
      autoPatchelfHook
      wrapGAppsHook4
    ];

    buildInputs = [
      gtk4
      libadwaita
      glib
      gobject-introspection
      cairo
      pango
      harfbuzz
      graphene
      gdk-pixbuf
      vulkan-loader
      librsvg
      webp-pixbuf-loader
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-libav
    ];

    dontConfigure = true;
    dontBuild = true;
    # Unpacking and relinking takes seconds; a remote builder would first have
    # to fetch the whole GTK/GStreamer closure (aarch64 ones may be emulated).
    preferLocalBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r bin share $out/
      runHook postInstall
    '';

    preFixup = ''
      gappsWrapperArgs+=(
        --set GDK_PIXBUF_MODULE_FILE ${pixbufLoaders}
        --prefix PATH : ${lib.makeBinPath [ffmpeg poppler-utils whisper-cpp xdg-utils]}
        --prefix XDG_DATA_DIRS : ${cantarell-fonts}/share:${jetbrains-mono}/share:${adwaita-icon-theme}/share
        --set CHATOT_NO_DESKTOP_ENTRY 1
        ${lib.optionalString (notificationSound != null) "--set CHATOT_NOTIFY_SOUND ${notificationSound}"}
      )
    '';

    meta = {
      description = "A native WhatsApp client for GNOME (GTK4 + libadwaita, whatsmeow)";
      homepage = "https://github.com/sezaru/chatot";
      license = lib.licenses.gpl3Plus;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      mainProgram = "chatot";
      platforms = ["x86_64-linux" "aarch64-linux"];
    };
  }

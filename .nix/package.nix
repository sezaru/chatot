# chatot as an installable desktop app: the cgo GTK4/libadwaita binary,
# wrapped so it finds GStreamer plugins (H.264 clips, voice notes), the
# pixbuf loaders (SVG), ffmpeg/poppler on PATH, and the mockup's UI fonts;
# plus the .desktop entry, AppStream metadata and icons under share/ so
# the shell, dock and notifications show chatot's own mark for app id
# com.sezdm.chatot. build-aux/nixos-flake/nix/package.nix repeats this
# wrapper around the prebuilt release binary; change both together.
{
  lib,
  buildGoModule,
  pkg-config,
  wrapGAppsHook4,
  gtk4,
  libadwaita,
  glib,
  gobject-introspection, # gotk4's gerror binds girepository at build time
  librsvg,
  webp-pixbuf-loader,
  gdk-pixbuf,
  runCommand,
  adwaita-icon-theme,
  gst_all_1,
  ffmpeg,
  poppler-utils,
  whisper-cpp,
  xdg-utils,
  cantarell-fonts,
  jetbrains-mono,
  # Audio file (anything GStreamer or ffmpeg decodes) that becomes the
  # default notification sound, replacing the built-in chime:
  #   chatot.override { notificationSound = ./whatsapp-tone.oga; }
  # The user's own pick in Preferences still wins over it.
  notificationSound ? null,
}: let
  appID = "com.sezdm.chatot";

  # gdk-pixbuf's loader cache with the SVG and WebP loaders on top of its
  # own: the app's mark is SVG and WhatsApp stickers are WebP. One merged
  # cache, since GDK reads a single GDK_PIXBUF_MODULE_FILE and
  # wrapGAppsHook4 only ever picks one package's.
  pixbufLoaders =
    runCommand "chatot-pixbuf-loaders.cache" {
      nativeBuildInputs = [gdk-pixbuf.dev];
    } ''
      gdk-pixbuf-query-loaders \
        ${gdk-pixbuf}/${gdk-pixbuf.moduleDir}/*.so \
        ${librsvg}/${gdk-pixbuf.moduleDir}/*.so \
        ${webp-pixbuf-loader}/${gdk-pixbuf.moduleDir}/*.so \
        > $out
    '';
  # The newest <release> in the metainfo is the version: a release bumps that
  # file (and the git tag) and nothing else. It is also stamped into the About
  # card through ldflags below.
  version = builtins.head (builtins.match
    ".*<releases>[^<]*<release version=\"([^\"]+)\".*"
    (builtins.readFile ../data/com.sezdm.chatot.metainfo.xml));
in
  buildGoModule {
    pname = "chatot";
    inherit version;

    # Only what the build reads: the Go tree and the embedded assets. The
    # mockups, docs and capture scratch stay out of the store path.
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [
        ../go.mod
        ../go.sum
        ../cmd
        ../internal
        ../data
      ];
    };

    vendorHash = "sha256-AmV3m8HjGC0A3Ykt4JiiGKoGQLxilXMcuxG0odFK7Xs=";
    # whatsmeow carries one local fix (see the patch's header), applied to
    # the vendored copy so the hash above covers it.
    overrideModAttrs = _: {
      postBuild = ''
        patch -p1 -d vendor/go.mau.fi/whatsmeow < ${../patches/whatsmeow-no-biz-response.patch}
      '';
    };

    subPackages = ["cmd/chatot"];

    # go-sqlite3 with FTS5 for message search; the fts5 amalgamation trips
    # -Werror=missing-braces under gcc.
    tags = ["sqlite_fts5"];
    ldflags = ["-X chatot/internal/ui.aboutVersion=${version}"];
    env.CGO_CFLAGS = "-Wno-error=missing-braces";

    nativeBuildInputs = [
      pkg-config
      wrapGAppsHook4
    ];

    buildInputs = [
      gtk4
      libadwaita
      glib
      gobject-introspection
      librsvg # gdk-pixbuf's SVG loader
      webp-pixbuf-loader # stickers
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-libav
    ];

    # The tests need a display for the GTK parts; they run in the devenv.
    doCheck = false;

    # wrapGAppsHook4 already wires GST_PLUGIN_SYSTEM_PATH_1_0, the GSettings
    # schemas and one package's pixbuf loader cache (librsvg's, which lacks
    # WebP; the merged one set here comes later in the args and wins). On
    # top: the tools the app shells out to; the fonts the design specifies
    # and the icon theme behind the UI's -symbolic names, both via
    # XDG_DATA_DIRS (fontconfig reads its fonts/, GTK its icons/), since
    # the hook only adds schema dirs; and no self-installed desktop entry —
    # this package ships its own.
    preFixup = ''
      gappsWrapperArgs+=(
        --set GDK_PIXBUF_MODULE_FILE ${pixbufLoaders}
        --prefix PATH : ${lib.makeBinPath [ffmpeg poppler-utils whisper-cpp xdg-utils]}
        --prefix XDG_DATA_DIRS : ${cantarell-fonts}/share:${jetbrains-mono}/share:${adwaita-icon-theme}/share
        --set CHATOT_NO_DESKTOP_ENTRY 1
        ${lib.optionalString (notificationSound != null) "--set CHATOT_NOTIFY_SOUND ${notificationSound}"}
      )
    '';

    # The same desktop entry and AppStream metadata the Flatpak ships
    # (data/), plus the icons from the UI assets.
    postInstall = ''
      install -Dm644 internal/ui/assets/chatot-icon.svg \
        $out/share/icons/hicolor/scalable/apps/${appID}.svg
      install -Dm644 internal/ui/assets/chatot-icon-512.png \
        $out/share/icons/hicolor/512x512/apps/${appID}.png
      install -Dm644 data/${appID}.desktop -t $out/share/applications
      install -Dm644 data/${appID}.metainfo.xml -t $out/share/metainfo
    '';

    meta = {
      description = "A native WhatsApp client for GNOME (GTK4 + libadwaita, whatsmeow)";
      homepage = "https://github.com/sezaru/chatot";
      license = lib.licenses.gpl3Plus;
      mainProgram = "chatot";
      platforms = lib.platforms.linux;
    };
  }

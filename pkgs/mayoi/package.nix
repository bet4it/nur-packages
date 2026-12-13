{
  lib,
  stdenv,
  buildGo127Module,
  fetchFromGitHub,
  fetchurl,
  wrapGAppsHook3,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  autoPatchelfHook,
  gtk3,
  glib,
  shared-mime-info,
  cairo,
  gdk-pixbuf,
  libepoxy,
  pango,
  atk,
  libx11,
  libsecret,
  libGL,
  libayatana-appindicator,
  libpulseaudio,
  alsa-lib,
  _experimental-update-script-combinators,
  nix-update-script,
  python3,
  writeShellApplication,
}:

let
  desktopItem = makeDesktopItem {
    name = "mayoi";
    desktopName = "Mayoi";
    exec = "mayoi %F";
    icon = "mayoi";
    comment = "A small, fast code editor";
    categories = [
      "Development"
      "TextEditor"
    ];
    mimeTypes = [
      "text/plain"
      "text/markdown"
      "text/x-markdown"
    ];
    startupWMClass = "Mayoi";
  };

  # MyGo pins a specific libghostty-vt snapshot in plugins/terminal/mygo-plugin.json
  # and validates its ABI at runtime via ghostty_type_json. The libghostty-vt in
  # nixpkgs does not match that exact ABI, so we fetch the upstream pinned prebuilt
  # library recorded in ghostty-vt.json (synced automatically by updateScript).
  ghosttyVtMeta = lib.importJSON ./ghostty-vt.json;
  ghosttyVt = fetchurl (
    ghosttyVtMeta.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}")
  );

  updateGhosttyVt = writeShellApplication {
    name = "mayoi-update-ghostty-vt";
    runtimeInputs = [ python3 ];
    text = ''
      python3 ${./update-ghostty-vt.py}
    '';
  };
in
buildGo127Module rec {
  pname = "mayoi";
  version = "0.23.12";

  src = fetchFromGitHub {
    owner = "sorrycc";
    repo = "Mayoi";
    rev = "v${version}";
    hash = "sha256-u6QMX4TjcYKQhU7BKKPEWj8yTLaTklkeI8lR5ngpr2k=";
  };

  vendorHash = "sha256-W7rrtodYDjfRGy2XPjRL8fo/2SHp0Z3mG3nXEGuW5aQ=";

  subPackages = [ "cmd/mayoi" ];

  tags = [ "mygo_noinspector" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/egoist/mygo.production=1"
    "-X github.com/egoist/mygo.packageName=Mayoi"
    "-X github.com/egoist/mygo.packageVersion=${version}"
    "-X github.com/egoist/mygo.packageIdentifier=dev.mayoi.editor"
  ];

  doCheck = false;

  nativeBuildInputs = [
    wrapGAppsHook3
    makeWrapper
    copyDesktopItems
    autoPatchelfHook
  ];

  # MyGo/GTK derive the Wayland app_id from the process name. Mayoi's
  # detached launcher restarts itself through os.Executable(), so keep the
  # real ELF at a stable basename instead of wrapping it as .mayoi-wrapped.
  dontWrapGApps = true;

  buildInputs = [
    gtk3
    glib
    cairo
    gdk-pixbuf
    libepoxy
    pango
    atk
    libx11
    libsecret
    libGL
    libayatana-appindicator
    libpulseaudio
    alsa-lib
    stdenv.cc.cc.lib
  ];

  desktopItems = [ desktopItem ];

  postInstall = ''
    mkdir -p "$out/libexec"
    mv "$out/bin/mayoi" "$out/libexec/mayoi"

    install -Dm644 resources/icon.png $out/share/icons/hicolor/1024x1024/apps/mayoi.png
    ln -s mayoi.png $out/share/icons/hicolor/1024x1024/apps/Mayoi.png

    install -Dm644 resources/icon.png $out/share/pixmaps/mayoi.png
    ln -s mayoi.png $out/share/pixmaps/Mayoi.png

    mkdir -p $out/lib/mayoi
    install -Dm755 ${ghosttyVt} $out/lib/mayoi/libghostty-vt.so
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --set MYGO_GHOSTTY_VT "$out/lib/mayoi/libghostty-vt.so"
      --prefix XDG_DATA_DIRS : "${shared-mime-info}/share"
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          gtk3
          glib
          cairo
          gdk-pixbuf
          libepoxy
          pango
          atk
          libx11
          libsecret
          libGL
          libayatana-appindicator
          libpulseaudio
          alsa-lib
        ]
      }
    )
  '';

  # Let wrapGAppsHook3 assemble its runtime environment, then put that
  # environment on a launcher without renaming the real executable.
  postFixup = ''
    makeWrapper "$out/libexec/mayoi" "$out/bin/mayoi" "''${gappsWrapperArgs[@]}"
    ln -s mayoi "$out/bin/Mayoi"
  '';

  passthru.updateScript = _experimental-update-script-combinators.sequence [
    (nix-update-script {
      extraArgs = [
        "--url=https://github.com/sorrycc/Mayoi"
        "--use-github-releases"
      ];
    })
    (lib.getExe updateGhosttyVt)
  ];

  meta = {
    description = "Small, fast code editor written in Go with native GPU UI via MyGo";
    homepage = "https://github.com/sorrycc/Mayoi";
    changelog = "https://github.com/sorrycc/Mayoi/releases/tag/v${version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "mayoi";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}

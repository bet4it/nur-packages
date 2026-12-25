{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  makeWrapper,
  fontconfig,
  libX11,
  libXcursor,
  libXext,
  libXfixes,
  libXi,
  libXrandr,
  libXrender,
  libxcb,
  libxkbcommon,
  wayland,
  git,
  openssh,
  poppler-utils,
  xdg-utils,
  nix-update-script,
}:

rustPlatform.buildRustPackage rec {
  pname = "winc";
  version = "0.3.1030";

  src = fetchFromGitHub {
    owner = "DEEIX-AI";
    repo = "Winc";
    rev = "v${version}";
    hash = "sha256-o79kwvV1AQsC6d3EvWu2+h1Jjhi8KT5YXFRiXqZlLOk=";
  };

  cargoHash = "sha256-ih4XxP1MWDukAUbzbE5Dgxx9OZpGiPt0p4UN7pUA7go=";

  cargoBuildFlags = [
    "--package"
    "winc"
    "--package"
    "winc-pty"
    "--package"
    "winc-server"
  ];

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];

  buildInputs = [ wayland ];

  # The terminal helper must sit next to winc. Remote Linux servers are looked
  # up under ../lib/winc relative to the main executable. This native server
  # requires a remote host with a compatible Nix store.
  postInstall = ''
    install -Dm755 $out/bin/winc-server \
      $out/lib/winc/winc-server-Linux-${stdenv.hostPlatform.parsed.cpu.name}
    rm $out/bin/winc-server

    install -Dm644 release/linux/winc.desktop $out/share/applications/winc.desktop
    install -Dm644 release/linux/winc-url-handler.desktop $out/share/applications/winc-url-handler.desktop
    install -Dm644 release/linux/winc.xml $out/share/mime/packages/winc.xml
    install -Dm644 crates/winc-app/assets/icon.svg \
      $out/share/icons/hicolor/scalable/apps/winc.svg
    install -Dm644 crates/winc-app/assets/file-icons/project.svg \
      $out/share/icons/hicolor/scalable/mimetypes/application-x-winc-project.svg
    install -Dm644 release/linux/file-manager/winc-open-file.desktop \
      release/linux/file-manager/winc-open-folder.desktop -t $out/share/kio/servicemenus
    install -Dm644 release/linux/file-manager/*.nemo_action -t $out/share/nemo/actions
    install -Dm644 LICENSE NOTICE -t $out/share/licenses/winc
  '';

  # Winit and CPUI load their X11, Wayland, xkbcommon, and fontconfig
  # libraries at runtime, so keep those libraries on the wrapped executable's
  # search path.
  postFixup = ''
    wrapProgram $out/bin/winc \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          fontconfig
          libX11
          libXcursor
          libXext
          libXfixes
          libXi
          libXrandr
          libXrender
          libxcb
          libxkbcommon
          wayland
        ]
      } \
      --suffix PATH : ${
        lib.makeBinPath [
          git
          openssh
          poppler-utils
          xdg-utils
        ]
      }
  '';

  # The upstream test suite needs a graphical session and external programs.
  doCheck = false;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--url=https://github.com/DEEIX-AI/Winc"
      "--use-github-releases"
    ];
  };

  meta = {
    description = "A lighter, faster desktop code editor";
    homepage = "https://winc.si";
    changelog = "https://github.com/DEEIX-AI/Winc/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    maintainers = [ ];
    mainProgram = "winc";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}

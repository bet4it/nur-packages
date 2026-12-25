{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  wayland,
  libX11,
  libxcb,
  libXcursor,
  libXi,
  libXrandr,
  sqlite,
  xdg-utils,
  nix-update-script,
}:

rustPlatform.buildRustPackage rec {
  pname = "plinth";
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "DEEIX-AI";
    repo = "plinth";
    rev = "v${version}";
    hash = "sha256-ZIp/wbF/b+WfPAz2ebKwz9r2ceBp26ikY2Pbm257kVU=";
  };

  cargoHash = "sha256-yEC5Rj+H2lzEHkYvB1rlNoWJ0iAp9iXqK18gQ4GJ8us=";

  cargoBuildFlags = [
    "--package"
    "plinth"
    "--package"
    "plinth-pty"
  ];

  nativeBuildInputs = [
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    fontconfig
    libxkbcommon
    wayland
    libX11
    libxcb
    libXcursor
    libXi
    libXrandr
    sqlite
  ];

  doCheck = false;

  postInstall = ''
    install -Dm644 release/linux/plinth.desktop \
      $out/share/applications/plinth.desktop
    install -Dm644 release/linux/plinth-url-handler.desktop \
      $out/share/applications/plinth-url-handler.desktop
    install -Dm644 crates/plinth-app/assets/icon.svg \
      $out/share/icons/hicolor/scalable/apps/plinth.svg
    install -Dm644 LICENSE NOTICE -t $out/share/licenses/plinth
  '';

  postFixup = ''
    wrapProgram $out/bin/plinth \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          fontconfig
          libxkbcommon
          wayland
          libX11
          libxcb
          libXcursor
          libXi
          libXrandr
          sqlite
        ]
      } \
      --suffix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--url=https://github.com/DEEIX-AI/plinth"
      "--use-github-releases"
    ];
  };

  meta = {
    description = "A local-first Markdown writing app";
    homepage = "https://github.com/DEEIX-AI/plinth";
    changelog = "https://github.com/DEEIX-AI/plinth/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    maintainers = [ ];
    mainProgram = "plinth";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}

{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  jq,
  moreutils,
  cmake,
  nix-update-script,
  rustPlatform,
  cargo-tauri,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  nodejs_22,
  pkg-config,
  wrapGAppsHook4,
  desktop-file-utils,
  writableTmpDirAsHomeHook,
  glib-networking,
  libayatana-appindicator,
  libsoup_3,
  openssl,
  sqlite,
  aws-lc,
  zstd,
  cacert,
  webkitgtk_4_1,
}:

let
  version = "0.19.4";

  # Prebuilt pdfium pinned to chromium/8172 (what liteparse-pdfium-sys
  # expects). Pointed at via env vars so its build script skips download.
  pdfiumAsset = {
    "x86_64-linux" = "pdfium-linux-x64";
    "aarch64-linux" = "pdfium-linux-arm64";
  }.${stdenv.hostPlatform.system} or (throw "no pdfium asset for ${stdenv.hostPlatform.system}");

  pdfium = stdenv.mkDerivation {
    pname = "pdfium-prebuilt";
    inherit version;
    src = fetchurl {
      url = "https://github.com/run-llama/pdfium-binaries/releases/download/chromium%2F8172/${pdfiumAsset}.tgz";
      hash = {
        "x86_64-linux" = "sha256-hWLytWv/d7Gp9VmAf7QTOjiX1SKJc7NZPPVvxTfDy40=";
        "aarch64-linux" = "sha256-sU9AomceyvbvLCEZ+o3A9ic7MtYUS6GR7SIGXc4A42c=";
      }.${stdenv.hostPlatform.system} or lib.fakeHash;
    };
    dontUnpack = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      tar xzf $src -C $out
      runHook postInstall
    '';
  };

  # tesseract-rs (via liteparse's `tesseract` feature) builds leptonica +
  # tesseract from source and downloads the source zips + traineddata unless
  # they already live under `$HOME/.tesseract-rs/`. Pre-fetch everything so
  # the build is fully offline.
  leptonicaSrc = fetchzip {
    url = "https://github.com/DanBloomberg/leptonica/archive/refs/tags/1.87.0.zip";
    hash = "sha256-d67gxWmWN3WfSPuHrjpC+emLyQswJbKV7gzm7D4bpI0=";
  };
  tesseractSrc = fetchzip {
    url = "https://github.com/tesseract-ocr/tesseract/archive/refs/tags/5.5.2.zip";
    hash = "sha256-VLmKwycJK66fFkdWOSYO5OJkJC8MTWKTQWIVb243ekc=";
  };
  engTraineddata = fetchurl {
    url = "https://github.com/tesseract-ocr/tessdata_best/raw/main/eng.traineddata";
    hash = "sha256-goCu0Hgv4nJXpo6hD+fvMkyg+Nhb0v0UXRwrVgvLZro=";
  };
  turTraineddata = fetchurl {
    url = "https://github.com/tesseract-ocr/tessdata_best/raw/main/tur.traineddata";
    hash = "sha256-4MMzjcF1A9x9M1pQfJrgGytGz9B1YRceHhrFXYXo5Dg=";
  };

  # Upstream bundles an offline lexicon database compiled from ECDICT at
  # build time via `pnpm dictionary:stage` (scripts/prepare-dictionary.mjs).
  # The script caches the downloaded CSV in $TMPDIR/agentero-dictionary-inputs/
  # by its sha256 checksum. Pre-fetch it so the database build runs offline.
  ecdict = fetchurl {
    url = "https://raw.githubusercontent.com/skywind3000/ECDICT/bc015ed2e24a7abef49fc6dbbb7fe32c1dadaf8b/ecdict.csv";
    hash = "sha256-GmlH4EeF22NhOpLhSQPNrnlU9+hIYLEOaOXHy7P5w88=";
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "agentero-app";
  inherit version;

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "poco-ai";
    repo = "Agentero";
    rev = "v${finalAttrs.version}";
    hash = "sha256-81aedHdSalxjXFp3Uijhuns6SCefNT5g681z71uIkoE=";
  };

  # Vendor the whole workspace so the `cli` member (built in preBuild) is
  # covered too. The repo ships a stale src-tauri/Cargo.lock that pins
  # agent-client-protocol 1.2.0 while the workspace lock pins 1.3.0, so
  # remove it to let cargo fall back to the workspace-root Cargo.lock.
  cargoRoot = "./.";
  buildAndTestSubdir = "src-tauri";
  cargoHash = "sha256-73oTes7cSkG/ZVW3Uvue8bN7VCcNsXDfuGjqNvNb8J4=";

  pnpmDeps = (fetchPnpmDeps.override { pnpm = pnpm_11; }) {
    inherit (finalAttrs) pname version src;
    fetcherVersion = 4;
    hash = "sha256-cHR6omTb+TmvFouKvy8N8RRyJA5uoG93Ii3bXMzW2S0=";
  };
  pnpmRoot = ".";

  doCheck = false;

  nativeBuildInputs = [
    cargo-tauri.hook
    cmake
    jq
    moreutils
    nodejs_22
    pnpm_11
    pnpmConfigHook
    pkg-config
    wrapGAppsHook4
    desktop-file-utils
    writableTmpDirAsHomeHook
  ];

  buildInputs = [
    glib-networking
    libayatana-appindicator
    libsoup_3
    openssl
    sqlite
    aws-lc
    zstd
    webkitgtk_4_1
  ];

  # tesseract-rs needs cmake for its sub-build but stdenv must not run a
  # top-level cmake configure.
  dontUseCmakeConfigure = true;

  env = {
    OPENSSL_NO_VENDOR = true;
    PDFIUM_LIB_PATH = "${pdfium}/lib";
    PDFIUM_INCLUDE_PATH = "${pdfium}/include";
  };

  preConfigure = ''
    export HOME=$TMPDIR
    # tesseract-rs 0.4.2 constructs a reqwest HTTP client in download_tessdata()
    # before checking whether tessdata files already exist on disk.
    export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
    mkdir -p "$HOME/.tesseract-rs/build/0.4.2/third_party" "$HOME/.tesseract-rs/tessdata"
    cp -r --no-preserve=mode ${leptonicaSrc} "$HOME/.tesseract-rs/build/0.4.2/third_party/leptonica"
    cp -r --no-preserve=mode ${tesseractSrc} "$HOME/.tesseract-rs/build/0.4.2/third_party/tesseract"
    chmod -R u+w "$HOME/.tesseract-rs/build/0.4.2/third_party"
    cp ${engTraineddata} "$HOME/.tesseract-rs/tessdata/eng.traineddata"
    cp ${turTraineddata} "$HOME/.tesseract-rs/tessdata/tur.traineddata"
  '';

  postPatch =
    ''
      rm -f src-tauri/Cargo.lock

      # Strip the upstream beforeBuildCommand (it runs `cargo build
      # -p agentero-cli` out-of-band, which fights the Nix cargo vendor),
      # remove externalBin (the CLI ships as a separate Nix package),
      # drop the bundled ACP adapter resources, and disable updater
      # artifacts.
      #
      # The bundled adapters are staged by upstream's scripts/
      # prepare-adapters.mjs (npm install of @agentclientprotocol/
      # claude-agent-acp + codex-acp at build time) and ship as an
      # offline-fallback adapter tier via `adapters/**/*` in bundle
      # resources. The staging requires network access, and the bundled
      # tier only serves when no PATH-installed adapter is found — in the
      # Nix context users manage claude/codex adapters through their own
      # package set anyway, so we drop the tier. The runtime in
      # registry/bundled.rs handles a missing adapters dir gracefully.
      jq '
        del(.build.beforeBuildCommand) |
        .bundle.externalBin = [] |
        .bundle.resources -= ["adapters/**/*", "cli"] |
        .bundle.createUpdaterArtifacts = false |
        .plugins.updater.endpoints = []
      ' src-tauri/tauri.conf.json | sponge src-tauri/tauri.conf.json
    ''
    + lib.optionalString stdenv.hostPlatform.isLinux ''
      # libappindicator-sys dlopens libayatana-appindicator3.so.1 at runtime;
      # autoPatchelf/wrapGApps can't catch it.
      substituteInPlace $cargoDepsCopy/*/libappindicator-sys-*/src/lib.rs \
        --replace-fail "libayatana-appindicator3.so.1" "${libayatana-appindicator}/lib/libayatana-appindicator3.so.1"
    '';

  # Stage pdfium, compile offline dictionary, and build frontend — the
  # tasks from the stripped beforeBuildCommand needed by tauri-build.
  preBuild = ''
    # 1) Stage pdfium shared library into src-tauri/pdfium/ so tauri-build's
    #    `resources: ["pdfium/*"]` glob matches. This replaces the upstream
    #    `pnpm pdfium:stage` (part of the stripped beforeBuildCommand).
    mkdir -p src-tauri/pdfium
    cp ${pdfium}/lib/libpdfium.so src-tauri/pdfium/libpdfium.so

    # 2) Stage dictionary inputs and build offline lexicon database
    #    so tauri-build's `resources: ["dictionary/*"]` glob matches.
    #    This replaces the upstream `pnpm dictionary:stage`.
    mkdir -p "$TMPDIR/agentero-dictionary-inputs"
    cp ${ecdict} "$TMPDIR/agentero-dictionary-inputs/1a6947e04785db63613a92e14903cdae7954f7e84860b10e68e5c7cbb3f9c3cf.csv"
    node scripts/prepare-dictionary.mjs

    # 3) Frontend (`pnpm build` from the stripped beforeBuildCommand).
    pnpm build
  '';

  # wrapGAppsHook4 wraps the binary with GTK/WebKit env; extend it with the
  # WebKit DMABUF flag + libpdfium's libstdc++ lookup path.
  preFixup = ''
    gappsWrapperArgs+=(
      --set WEBKIT_DISABLE_DMABUF_RENDERER 1
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ stdenv.cc.cc.lib pdfium ]}
    )
  '';

  postInstall = ''
    # Rename the PATH entry from `agentero` (the cargo bin name) to
    # `agentero-app` so it does not collide with the headless CLI package's
    # `agentero` command in a shared environment (buildEnv). wrapGAppsHook4
    # runs later in fixupPhase and wraps `bin/agentero-app`.
    mv "$out/bin/agentero" "$out/bin/agentero-app"

    # Tauri/GTK (without GtkApplication) derives the X11 WM_CLASS and the
    # Wayland app_id from the binary name (g_get_prgname), which is
    # `agentero-app` after the rename above — verified via `xprop WM_CLASS`
    # = "agentero-app", "Agentero-app". GNOME Shell matches running windows
    # to .desktop files by the app_id / WM_CLASS against the .desktop
    # filename and StartupWMClass. If they don't match, the taskbar/dock
    # shows no icon. Align all three with the binary name.
    if [ -f "$out/share/applications/Agentero.desktop" ]; then
      mv "$out/share/applications/Agentero.desktop" \
        "$out/share/applications/agentero-app.desktop"
      desktop-file-edit \
        --set-comment "AI coding agent desktop app" \
        --set-key="Exec" --set-value="agentero-app" \
        --set-key="Icon" --set-value="agentero-app" \
        --set-key="Keywords" --set-value="ai;agent;tauri;coding;vault;" \
        --set-key="StartupWMClass" --set-value="agentero-app" \
        --set-key="Categories" --set-value="Development;Utility;" \
        "$out/share/applications/agentero-app.desktop"
    fi

    for icon in "$out"/share/icons/hicolor/*/apps/agentero.png; do
      mv "$icon" "$(dirname "$icon")/agentero-app.png"
    done
  '';

  passthru = {
    inherit pdfium;
    updateScript = nix-update-script {
      extraArgs = [
        "--subpackage=pnpmDeps"
        "--url=https://github.com/poco-ai/Agentero"
        "--use-github-releases"
        "--version-regex=^v([0-9]+\\.[0-9]+\\.[0-9]+)$"
      ];
    };
  };

  meta = {
    description = "AI coding agent desktop app (Tauri)";
    homepage = "https://github.com/poco-ai/Agentero";
    changelog = "https://github.com/poco-ai/Agentero/releases/tag/v${version}";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "agentero-app";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})

{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  rustPlatform,
  buildGo127Module,
  electron_44,
  nodejs_22,
  p7zip,
  asar,
  ast-grep,
  makeWrapper,
  pkg-config,
  at-spi2-core,
  glib,
  libayatana-appindicator,
  xdg-utils,
  bubblewrap,
  nix-update-script,
}:

let
  version = "1.28.7-3";
  upstreamVersion = lib.head (lib.splitString "-" version);

  src = fetchFromGitHub {
    owner = "xxnuo";
    repo = "gemini-desktop-linux";
    rev = "v${version}";
    hash = "sha256-PbH51cixWyhPultqx1pJVa++56TZuO/ZvW0VPCNy4NY=";
  };

  crx = fetchurl {
    name = "Gemini-${upstreamVersion}.crx3";
    url = "https://dl.google.com/release2/Google%20DeepMind/i34oq7qf64m3rcwc4yzyvwy4g4_${upstreamVersion}/-533dd80c-942a-4464-b6a9-2e59428d784e-_${upstreamVersion}_all_cmibekepcjsvnrs6sf6ip4q5k4.crx3";
    hash = "sha256-lv7NTbQ+RAOoEgU2rT74et5lpjNkp+Y69P/vq9Obcng=";
  };

  connector = buildGo127Module {
    pname = "gemini-desktop-connector";
    inherit version src;
    modRoot = "gemini-desktop-bin/connector";
    subPackages = [ "cmd/gemini-connector" ];
    vendorHash = "sha256-0hZHgo149r9e/srzlR3CF1QnUN938xGysXCVCLusTns=";
    doCheck = false;
    ldflags = [
      "-s"
      "-w"
    ];
    postPatch = ''
      substituteInPlace gemini-desktop-bin/connector/internal/tools/sandbox.go \
        --replace-fail '"/usr", "/bin", "/sbin", "/lib", "/lib64",' \
          '"/usr", "/bin", "/sbin", "/lib", "/lib64", "/nix/store", "/run/current-system", "/etc/profiles", "/etc/static",' \
        --replace-fail '"PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",' \
          '"PATH": "/etc/profiles/per-user/" + os.Getenv("USER") + "/bin:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",'
    '';
  };
in
rustPlatform.buildRustPackage rec {
  pname = "gemini-desktop";
  inherit version src;

  cargoRoot = "gemini-desktop-bin";
  cargoHash = "sha256-tJlGlyq3oIuyPMUD7WE8vT/78ewqp/EwgZgqmiiRGtc=";
  doCheck = false;

  nativeBuildInputs = [
    asar
    ast-grep
    makeWrapper
    nodejs_22
    p7zip
    pkg-config
  ];

  buildInputs = [
    at-spi2-core
    glib
  ];

  preBuild = ''
    app_dir="$NIX_BUILD_TOP/gemini-desktop-app"
    rm -rf "$app_dir" "$NIX_BUILD_TOP/gemini-desktop-installer" "$NIX_BUILD_TOP/gemini-desktop-payload"
    mkdir -p "$NIX_BUILD_TOP/gemini-desktop-installer" "$NIX_BUILD_TOP/gemini-desktop-payload"

    7z x -y ${crx} \
      "-o$NIX_BUILD_TOP/gemini-desktop-installer" \
      "GeminiSetup-teamfood-${upstreamVersion}_uncompressed.exe" >/dev/null
    7z x -y "$NIX_BUILD_TOP/gemini-desktop-installer/GeminiSetup-teamfood-${upstreamVersion}_uncompressed.exe" \
      "-o$NIX_BUILD_TOP/gemini-desktop-payload" \
      "app-${upstreamVersion}/resources/*" "app-${upstreamVersion}/GEMINI_BUILD_INFO.txt" >/dev/null
    asar extract \
      "$NIX_BUILD_TOP/gemini-desktop-payload/app-${upstreamVersion}/resources/app.asar" \
      "$app_dir"
    rm -f "$app_dir/src/gemini_native.node" "$app_dir/assets/icon.ico"

    GEMINI_PKGVER="${upstreamVersion}" node gemini-desktop-bin/prepare.cjs \
      "$app_dir" gemini-desktop-bin/linux-patches.json
    install -Dm644 gemini-desktop-bin/linux.cjs "$app_dir/src/linux.cjs"
    install -Dm644 gemini-desktop-bin/linux-auth.cjs "$app_dir/src/linux-auth.cjs"
    install -Dm644 gemini-desktop-bin/linux-userscripts.cjs "$app_dir/src/linux-userscripts.cjs"
    install -Dm644 gemini-desktop-bin/linux-settings-userscripts.js \
      "$app_dir/src/settings/linux-settings-userscripts.js"
    for builtin in userscripts/*.js; do
      [ -f "$builtin" ] || continue
      install -Dm644 "$builtin" "$app_dir/userscripts/$(basename "$builtin")"
    done
  '';

  buildPhase = ''
    runHook preBuild

    cargo build --release --locked --offline \
      --manifest-path gemini-desktop-bin/Cargo.toml \
      --target ${stdenv.hostPlatform.rust.rustcTarget} \
      --target-dir "$NIX_BUILD_TOP/gemini-desktop-target"
    install -Dm755 \
      "$NIX_BUILD_TOP/gemini-desktop-target/${stdenv.hostPlatform.rust.rustcTarget}/release/libgemini_native.so" \
      "$NIX_BUILD_TOP/gemini-desktop-app/src/gemini_native.node"
    install -Dm755 ${connector}/bin/gemini-connector \
      "$NIX_BUILD_TOP/gemini-desktop-app/gemini-connector"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -d "$out/lib/gemini-desktop"
    cp -a "$NIX_BUILD_TOP/gemini-desktop-app/." "$out/lib/gemini-desktop/"

    install -Dm755 gemini-desktop-bin/gemini-desktop "$out/bin/gemini-desktop"
    substituteInPlace "$out/bin/gemini-desktop" \
      --replace-fail /usr/bin/electron44 ${lib.getExe electron_44} \
      --replace-fail /usr/lib/gemini-desktop "$out/lib/gemini-desktop"

    install -Dm644 gemini-desktop-bin/com.google.Gemini.desktop \
      "$out/share/applications/com.google.Gemini.desktop"
    install -Dm644 "$NIX_BUILD_TOP/gemini-desktop-app/assets/icon.png" \
      "$out/share/icons/hicolor/256x256/apps/gemini-desktop.png"
    install -Dm644 gemini-desktop-bin/LICENSE gemini-desktop-bin/UPSTREAM-NOTICE \
      -t "$out/share/licenses/gemini-desktop"
    install -Dm644 README.md "$out/share/doc/gemini-desktop/README.md"

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/bin/gemini-desktop" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          at-spi2-core
          glib
          libayatana-appindicator
        ]
      } \
      --suffix PATH : ${lib.makeBinPath [ xdg-utils bubblewrap ]} \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--url=https://github.com/xxnuo/gemini-desktop-linux"
      "--use-github-releases"
    ];
  };

  meta = {
    description = "Unofficial Linux port of the official Google Gemini desktop app";
    homepage = "https://github.com/xxnuo/gemini-desktop-linux";
    changelog = "https://github.com/xxnuo/gemini-desktop-linux/releases/tag/v${version}";
    license = [
      lib.licenses.unfree
      lib.licenses.mit
    ];
    maintainers = [ ];
    mainProgram = "gemini-desktop";
    # The upstream CRX and the Linux native integration currently target x86_64 only.
    broken = !stdenv.hostPlatform.isx86_64;
    platforms = [ "x86_64-linux" ];
  };
}

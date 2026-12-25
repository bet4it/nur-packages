{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  oniguruma,
  darwin,
  nix-update-script,
}:

rustPlatform.buildRustPackage rec {
  pname = "gitty";
  version = "0.3.1";

  src = fetchFromGitHub {
    owner = "VedangP57";
    repo = "gitty";
    tag = "v${version}";
    hash = "sha256-N2679I6IFvzC0LKylk/n5/LXG75r/UzE7toCZ347z+U=";
  };

  cargoHash = "sha256-VUSgFdabWVa2UDisfY3XTHCeINXKJS7Kff1CFckcmNo=";

  cargoBuildFlags = [
    "-p"
    "gitty-cli"
  ];

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    oniguruma
  ] ++ lib.optionals stdenv.hostPlatform.isDarwin [
    darwin.apple_sdk.frameworks.CoreServices
  ];

  env = {
    RUSTONIG_SYSTEM_LIBONIG = "1";
  };

  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Fast terminal git client with the GitHub Desktop experience";
    homepage = "https://gitty.runs-on.dev";
    changelog = "https://github.com/VedangP57/gitty/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "gitty";
    platforms = lib.platforms.unix;
  };
}

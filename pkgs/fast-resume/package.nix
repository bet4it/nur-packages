{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "fast-resume";
  version = "2.17.0";

  src = fetchFromGitHub {
    owner = "angristan";
    repo = "fast-resume";
    tag = "v${version}";
    hash = "sha256-ghZTbo1sniEdsBPDBJUOQ8tUIzTDhq7SleqRxmRDWYo=";
  };

  cargoHash = "sha256-qikgcGhL/DYUYWI2dqulk8qAL0jzkwKCetLLsvYANB4=";

  dontCargoUseSystemLibs = true;

  meta = {
    description = "Fuzzy finder for coding agent session history";
    homepage = "https://github.com/angristan/fast-resume";
    license = lib.licenses.mit;
    mainProgram = "fr";
  };
}

{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "fast-resume";
  version = "2.17.1";

  src = fetchFromGitHub {
    owner = "angristan";
    repo = "fast-resume";
    tag = "v${version}";
    hash = "sha256-AOI1buXwFw3iNMfO9oSnaRMQ3fEr6kbTJ6we0aGYV7Q=";
  };

  cargoHash = "sha256-4n5kokFHB4nsiEvRC6OWxN+501R+agRJ6INRe0wtBOA=";

  dontCargoUseSystemLibs = true;

  meta = {
    description = "Fuzzy finder for coding agent session history";
    homepage = "https://github.com/angristan/fast-resume";
    license = lib.licenses.mit;
    mainProgram = "fr";
  };
}

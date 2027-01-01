{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "fast-resume";
  version = "2.17.2";

  src = fetchFromGitHub {
    owner = "angristan";
    repo = "fast-resume";
    tag = "v${version}";
    hash = "sha256-ytoJuoK3c2KssWNhJIGX7TLgXAigolGroQHhlJnPCng=";
  };

  cargoHash = "sha256-A0I2mkrllSJSVffltoSKR/Ne/+bx/zSpAOHigMuN984=";

  dontCargoUseSystemLibs = true;

  meta = {
    description = "Fuzzy finder for coding agent session history";
    homepage = "https://github.com/angristan/fast-resume";
    license = lib.licenses.mit;
    mainProgram = "fr";
  };
}

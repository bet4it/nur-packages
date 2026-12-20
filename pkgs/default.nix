{ pkgs }:
rec {
  agentero = pkgs.callPackage ./agentero/package.nix { };
  agentero-app = pkgs.callPackage ./agentero-app/package.nix { };
  agy-swap = pkgs.callPackage ./agy-swap/package.nix { };
  agy-switch = pkgs.callPackage ./agy-switch/package.nix { };
  cc-session = pkgs.callPackage ./cc-session/package.nix { };
  colamd = pkgs.callPackage ./colamd/package.nix { };
  cc-sessions-viewer = pkgs.callPackage ./cc-sessions-viewer/package.nix { };
  claude-code-history-viewer = pkgs.callPackage ./claude-code-history-viewer/package.nix { };
  milkup = pkgs.callPackage ./milkup/package.nix { };
  meku = pkgs.callPackage ./meku/package.nix { };
  markra = pkgs.callPackage ./markra/package.nix { };
  netcatty = pkgs.callPackage ./netcatty/package.nix { };
  nyaterm = pkgs.callPackage ./nyaterm/package.nix { };
  oxideterm = pkgs.callPackage ./oxideterm/package.nix { };
  plinth = pkgs.callPackage ./plinth/package.nix { };
  shell360 = pkgs.callPackage ./shell360/package.nix { };
  spool = pkgs.callPackage ./spool/package.nix { };
  spool-app = pkgs.callPackage ./spool-app/package.nix { };
  tizumark = pkgs.callPackage ./tizumark/package.nix { };
  usbee = pkgs.callPackage ./usbee/package.nix { inherit usbeehive; };
  vmark = pkgs.callPackage ./vmark/package.nix { };
  usbeehive = pkgs.callPackage ./usbeehive/package.nix { };
  winc = pkgs.callPackage ./winc/package.nix { };
  fast-resume = pkgs.callPackage ./fast-resume/package.nix { };
  fulgur = pkgs.callPackage ./fulgur/package.nix { };
  gitdesktop = pkgs.callPackage ./gitdesktop/package.nix { };
  horsemd = pkgs.callPackage ./horsemd/package.nix { };
  mayoi = pkgs.callPackage ./mayoi/package.nix { };
  pwrdisk = pkgs.callPackage ./pwrdisk/package.nix { };
  bowel = pkgs.callPackage ./bowel/package.nix { };
  gitty = pkgs.callPackage ./gitty/package.nix { };
  quinjet = pkgs.callPackage ./quinjet/package.nix { };
  sniffy = pkgs.callPackage ./sniffy/package.nix { };
  gemini-desktop = pkgs.callPackage ./gemini-desktop/package.nix { };
}

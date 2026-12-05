#!/usr/bin/env python3
"""Sync pkgs/mayoi/ghostty-vt.json from MyGo's embedded plugin manifest."""

import json
import os
import subprocess
from pathlib import Path

PLATFORM_MAP = {
    "x86_64-linux": "linux-amd64",
    "aarch64-linux": "linux-arm64",
}


def nix_sri_sha256(hex_hash: str) -> str:
    return subprocess.check_output(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", hex_hash],
        text=True,
    ).strip()


def resolve_go_modules(attr: str) -> Path:
    if os.environ.get("UPDATE_NIX_FLAKE"):
        cmd = ["nix", "build", "--no-link", "--print-out-paths", f".#{attr}.goModules"]
    else:
        cmd = ["nix-build", "--no-link", "-A", f"{attr}.goModules"]
    return Path(subprocess.check_output(cmd, text=True).strip())


def find_manifest(go_modules: Path) -> Path:
    direct = go_modules / "github.com/egoist/mygo/plugins/terminal/mygo-plugin.json"
    if direct.is_file():
        return direct
    for candidate in sorted(go_modules.rglob("mygo-plugin.json")):
        if candidate.parent.name == "terminal":
            return candidate
    raise FileNotFoundError(
        f"Could not find plugins/terminal/mygo-plugin.json under {go_modules}"
    )


def main() -> None:
    attr = os.environ.get("UPDATE_NIX_ATTR_PATH", "mayoi")
    go_modules = resolve_go_modules(attr)
    manifest_path = find_manifest(go_modules)
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))

    libs = [
        entry
        for entry in manifest.get("libraries", [])
        if entry.get("name") == "libghostty-vt"
    ]
    if not libs:
        raise ValueError(f"No libghostty-vt entry found in {manifest_path}")
    files = libs[0]["files"]

    out = {
        nix_sys: {
            "url": files[go_key]["url"],
            "hash": nix_sri_sha256(files[go_key]["sha256"]),
        }
        for nix_sys, go_key in PLATFORM_MAP.items()
    }

    target = Path(f"pkgs/{attr}/ghostty-vt.json")
    target.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()

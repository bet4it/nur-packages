#!/usr/bin/env python3
"""Sync gemini-desktop's CRX URL and SRI hash from the upstream PKGBUILD."""

import base64
import os
import re
import subprocess
from pathlib import Path

PACKAGE_NIX = Path("pkgs/gemini-desktop/package.nix")


def hex_to_sri_sha256(hex_hash: str) -> str:
    digest = bytes.fromhex(hex_hash)
    return f"sha256-{base64.b64encode(digest).decode('ascii')}"


def resolve_src(attr: str) -> Path:
    if os.environ.get("UPDATE_NIX_FLAKE"):
        cmd = ["nix", "build", "--no-link", "--print-out-paths", f".#{attr}.src"]
    else:
        cmd = ["nix-build", "--no-link", "-A", f"{attr}.src"]
    return Path(subprocess.check_output(cmd, text=True).strip())


def parse_crx_from_pkgbuild(pkgbuild: str) -> tuple[str, str]:
    url_match = re.search(
        r'"Gemini-\$\{pkgver\}\.crx3::(https://[^"]+)"',
        pkgbuild,
    )
    if not url_match:
        raise ValueError("Could not find Gemini CRX URL in upstream PKGBUILD")

    url = url_match.group(1).replace("${pkgver}", "${upstreamVersion}")

    sha_match = re.search(
        r"sha256sums=\(\s*'([0-9a-fA-F]{64})'",
        pkgbuild,
    )
    if not sha_match:
        raise ValueError("Could not find CRX sha256sum in upstream PKGBUILD")

    sri_hash = hex_to_sri_sha256(sha_match.group(1))
    return url, sri_hash


def main() -> None:
    attr = os.environ.get("UPDATE_NIX_ATTR_PATH", "gemini-desktop")
    src = resolve_src(attr)
    pkgbuild_path = src / "gemini-desktop-bin" / "PKGBUILD"
    pkgbuild = pkgbuild_path.read_text(encoding="utf-8")

    crx_url, crx_hash = parse_crx_from_pkgbuild(pkgbuild)
    text = PACKAGE_NIX.read_text(encoding="utf-8")

    crx_block_re = re.compile(
        r'(crx\s*=\s*fetchurl\s*\{.*?url\s*=\s*")[^"]+(";.*?hash\s*=\s*")[^"]+(";)',
        re.DOTALL,
    )
    updated, count = crx_block_re.subn(
        rf"\g<1>{crx_url}\g<2>{crx_hash}\g<3>",
        text,
        count=1,
    )
    if count != 1:
        raise ValueError(f"Could not update crx fetchurl block in {PACKAGE_NIX}")

    if updated != text:
        PACKAGE_NIX.write_text(updated, encoding="utf-8")
        print(f"Updated CRX metadata for {attr}:")
        print(f"  url:  {crx_url}")
        print(f"  hash: {crx_hash}")
    else:
        print(f"CRX metadata already up to date for {attr}.")


if __name__ == "__main__":
    main()

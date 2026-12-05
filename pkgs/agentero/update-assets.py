#!/usr/bin/env python3
"""Sync pkgs/agentero*/assets.json from upstream src and vendored Cargo crates."""

import argparse
import json
import os
import re
import subprocess
import urllib.parse
from pathlib import Path

PDFIUM_ASSETS = {
    "x86_64-linux": "pdfium-linux-x64.tgz",
    "aarch64-linux": "pdfium-linux-arm64.tgz",
}


def nix_sri_sha256(raw_hash: str) -> str:
    return subprocess.check_output(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash],
        text=True,
    ).strip()


def prefetch_sri(url: str, *, unpack: bool, existing: dict | None) -> dict[str, str]:
    if existing and existing.get("url") == url and existing.get("hash"):
        return {"url": url, "hash": existing["hash"]}
    cmd = ["nix-prefetch-url", "--type", "sha256"]
    if unpack:
        cmd.append("--unpack")
    cmd.append(url)
    raw = subprocess.check_output(cmd, text=True).strip()
    return {"url": url, "hash": nix_sri_sha256(raw)}


def resolve_attrs(attr: str) -> tuple[Path, Path]:
    if os.environ.get("UPDATE_NIX_FLAKE"):
        cmd = [
            "nix",
            "build",
            "--no-link",
            "--print-out-paths",
            f".#{attr}.src",
            f".#{attr}.cargoDeps",
        ]
    else:
        cmd = ["nix-build", "--no-link", "-A", f"{attr}.src", "-A", f"{attr}.cargoDeps"]
    lines = subprocess.check_output(cmd, text=True).strip().splitlines()
    if len(lines) != 2:
        raise RuntimeError(f"Unexpected nix output for {attr}: {lines}")
    return Path(lines[0]), Path(lines[1])


def find_vendored_crate(cargo_deps: Path, prefix: str) -> Path:
    candidates = sorted(
        p
        for p in cargo_deps.glob(f"source-*/{prefix}-*")
        if (p / "Cargo.toml").is_file() and (p / "build.rs").is_file()
    )
    if not candidates:
        raise FileNotFoundError(
            f"Could not find vendored crate {prefix}-* under {cargo_deps}"
        )
    return candidates[0]


def extract_rust_const(text: str, name: str) -> str:
    match = re.search(rf'const\s+{re.escape(name)}\s*:\s*&str\s*=\s*"([^"]+)"', text)
    if not match:
        raise ValueError(f"Could not find const {name} in Rust source")
    return match.group(1)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--with-ecdict", action="store_true")
    args = parser.parse_args()

    attr = os.environ.get("UPDATE_NIX_ATTR_PATH")
    if not attr:
        attr = "agentero-app" if args.with_ecdict else "agentero"

    target = Path(f"pkgs/{attr}/assets.json")
    existing = json.loads(target.read_text(encoding="utf-8")) if target.is_file() else {}

    src_dir, cargo_deps = resolve_attrs(attr)

    tesseract_rs = find_vendored_crate(cargo_deps, "tesseract-rs")
    tesseract_toml = (tesseract_rs / "Cargo.toml").read_text(encoding="utf-8")
    ver_match = re.search(r'^version\s*=\s*"([^"]+)"', tesseract_toml, re.MULTILINE)
    if not ver_match:
        raise ValueError(f"Could not parse version from {tesseract_rs / 'Cargo.toml'}")
    tesseract_rs_version = ver_match.group(1)

    tesseract_build = (tesseract_rs / "build.rs").read_text(encoding="utf-8")
    leptonica_url = extract_rust_const(tesseract_build, "LEPTONICA_URL")
    tesseract_url = extract_rust_const(tesseract_build, "TESSERACT_URL")

    pdfium_sys = find_vendored_crate(cargo_deps, "liteparse-pdfium-sys")
    pdfium_build = (pdfium_sys / "build.rs").read_text(encoding="utf-8")
    pdfium_tag = extract_rust_const(pdfium_build, "PDFIUM_RELEASE_TAG")
    pdfium_base_url = extract_rust_const(pdfium_build, "PDFIUM_RELEASE_URL")
    tag_encoded = urllib.parse.quote(pdfium_tag, safe="")

    existing_pdfium = existing.get("pdfium", {})
    out: dict[str, object] = {
        "tesseractRsVersion": tesseract_rs_version,
        "leptonicaSrc": prefetch_sri(
            leptonica_url, unpack=True, existing=existing.get("leptonicaSrc")
        ),
        "tesseractSrc": prefetch_sri(
            tesseract_url, unpack=True, existing=existing.get("tesseractSrc")
        ),
        "pdfium": {
            nix_sys: prefetch_sri(
                f"{pdfium_base_url}/{tag_encoded}/{asset}",
                unpack=False,
                existing=existing_pdfium.get(nix_sys),
            )
            for nix_sys, asset in PDFIUM_ASSETS.items()
        },
    }

    if args.with_ecdict:
        sources = json.loads(
            (src_dir / "resources/dictionary/sources.json").read_text(encoding="utf-8")
        )
        ecdict = sources["ecdict"]
        out["ecdict"] = {
            "url": ecdict["url"],
            "sha256": ecdict["sha256"],
            "hash": nix_sri_sha256(ecdict["sha256"]),
        }

    target.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()

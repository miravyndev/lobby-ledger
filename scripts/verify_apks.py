#!/usr/bin/env python3
"""Checks the built Lobby Ledger APKs before they reach the release.

For every dist/*.apk this prints its size, SHA-256 and the native libraries
per ABI, then fails (exit 1) when:

  * an ABI folder lacks the Flutter engine (libflutter.so or libapp.so), so the
    app could not start on that ABI;
  * a split APK (lobby-ledger-<version>-<abi>.apk) carries anything other than
    its single, matching ABI;
  * the universal APK is missing an ABI that the split builds cover;
  * the bundled Flutter assets (the app icon and splash mark) are not inside
    the APK, or there is no classes.dex.

It also checks the binary manifest: Lobby Ledger is offline-first, and since
v0.3.0 it asks for INTERNET only for the live rates screen, so that line
should read "REQUESTED" (the app icon, splash and package name must be there
too).

Usage: python3 scripts/verify_apks.py [--dist dist]
"""

from __future__ import annotations

import argparse
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENGINE_LIBS = ("libflutter.so", "libapp.so")
ABI_ORDER = ["arm64-v8a", "armeabi-v7a", "x86_64"]
REQUIRED_ASSETS = (
    "assets/flutter_assets/assets/app_icon.png",
    "assets/flutter_assets/assets/splash_logo.png",
)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def apk_libs(path: Path) -> dict[str, list[str]]:
    """{abi: sorted .so names} for every lib/<abi>/*.so in the APK."""
    libs: dict[str, list[str]] = {}
    with zipfile.ZipFile(path) as z:
        for name in z.namelist():
            parts = name.split("/")
            if len(parts) == 3 and parts[0] == "lib" and parts[2].endswith(".so"):
                libs.setdefault(parts[1], []).append(parts[2])
    return {abi: sorted(names) for abi, names in libs.items()}


def apk_has(path: Path, entry: str) -> bool:
    with zipfile.ZipFile(path) as z:
        return entry in z.namelist()


def manifest_permissions(path: Path) -> tuple[bool, bool]:
    """(has_package, has_internet) read out of the binary AndroidManifest."""
    with zipfile.ZipFile(path) as z:
        try:
            data = z.read("AndroidManifest.xml")
        except KeyError:
            return False, False
    pkg = "dev.miravyndev.lobbyledger"
    net = "android.permission.INTERNET"
    hits_pkg = pkg.encode("utf-8") in data or pkg.encode("utf-16-le") in data
    hits_net = net.encode("utf-8") in data or net.encode("utf-16-le") in data
    return hits_pkg, hits_net


def abi_sort_key(abi: str):
    return (ABI_ORDER.index(abi) if abi in ABI_ORDER else len(ABI_ORDER), abi)


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify the APKs in dist/ before release.")
    ap.add_argument("--dist", default=str(ROOT / "dist"))
    args = ap.parse_args()

    dist = Path(args.dist)
    apks = sorted(dist.glob("*.apk"))
    if not apks:
        print(f"FAIL: no APKs in {dist}")
        return 1

    problems: list[str] = []
    universal_abis: set[str] = set()
    split_abis: set[str] = set()

    for apk in apks:
        libs = apk_libs(apk)
        abis = sorted(libs.keys(), key=abi_sort_key)
        size = apk.stat().st_size
        name = apk.name
        is_universal = "-universal" in name
        print(f"\n== {name}")
        print(f"   size   {size} bytes ({size / (1024 * 1024):.2f} MB)")
        print(f"   sha256 {sha256_file(apk)}")
        print(f"   ABIs   {', '.join(abis) if abis else '(none)'}")

        if not abis:
            problems.append(f"{name}: contains no native libraries")
        for abi in abis:
            for engine in ENGINE_LIBS:
                if engine not in libs[abi]:
                    problems.append(f"{name}: {abi} has no {engine}")
            with zipfile.ZipFile(apk) as z:
                info = next((i for i in z.infolist() if i.filename == f"lib/{abi}/libapp.so"), None)
            if info is not None:
                print(f"   {abi}: {', '.join(libs[abi])} (libapp.so {info.file_size / 1024:.0f} KB)")

        if not apk_has(apk, "classes.dex"):
            problems.append(f"{name}: no classes.dex")
        for asset in REQUIRED_ASSETS:
            if not apk_has(apk, asset):
                problems.append(f"{name}: missing bundled asset {asset}")

        has_pkg, has_net = manifest_permissions(apk)
        print(f"   manifest package {'ok' if has_pkg else 'not found'}; "
              f"INTERNET permission {'REQUESTED' if has_net else 'not requested'}")
        if not has_net:
            problems.append(f"{name}: does not ask for android.permission.INTERNET (needed by the live rates screen)")
        if not has_pkg:
            problems.append(f"{name}: manifest package dev.miravyndev.lobbyledger not found")

        if is_universal:
            universal_abis = set(abis)
        else:
            if len(abis) != 1:
                problems.append(f"{name}: split APK must carry exactly one ABI, found {abis}")
            else:
                abi = abis[0]
                split_abis.add(abi)
                if not name.endswith(f"-{abi}.apk"):
                    problems.append(f"{name}: file name does not match its ABI {abi}")
                if abi not in ABI_ORDER:
                    problems.append(f"{name}: unexpected ABI {abi}")

    if universal_abis:
        missing = sorted(split_abis - universal_abis, key=abi_sort_key)
        if missing:
            problems.append(f"universal APK is missing ABIs present in split APKs: {', '.join(missing)}")
        print(f"\nuniversal ABIs: {', '.join(sorted(universal_abis, key=abi_sort_key))}")
    print(f"split ABIs:     {', '.join(sorted(split_abis, key=abi_sort_key)) or '(none)'}")

    expected = {"arm64-v8a", "armeabi-v7a", "x86_64"}
    absent = sorted(expected - (universal_abis | split_abis), key=abi_sort_key)
    if absent:
        print(f"note: no APK carries these ABIs: {', '.join(absent)}")

    if problems:
        print("\nFAIL:")
        for p in problems:
            print("  -", p)
        return 1
    print("\nOK: every APK carries its Flutter engine and bundled assets, and only asks for INTERNET for rates.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

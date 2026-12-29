#!/usr/bin/env python3
"""Build a Windows x64 release with the standalone sprint and no original game data."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
IGNORE = shutil.ignore_patterns("._*", ".DS_Store", ".godot", "windows-fonts.bin")


def export_hd(godot, template, work, player):
    project = work / "godot"
    shutil.copytree(ROOT / "godot", project, ignore=IGNORE)
    shutil.copyfile(ROOT / "assets/rr95.ico", project / "rr95.ico")
    with (project / "export_presets.cfg").open("a", encoding="utf-8") as presets:
        presets.write('\napplication/icon="res://rr95.ico"\napplication/modify_resources=true\n')
        if template:
            path = json.dumps(template.resolve(strict=True).as_posix(), ensure_ascii=False)
            presets.write(f"custom_template/release={path}\n")
    for args in (["--import"], ["--check-only", "--script", "res://main.gd"],
                 ["--export-release", "Windows Desktop", str(player / "RideHD.exe")]):
        result = subprocess.run([godot, "--headless", "--path", str(project), *args],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if result.returncode or b"SCRIPT ERROR:" in result.stdout or b"ERROR:" in result.stdout:
            raise SystemExit(result.stdout.decode("utf-8", errors="replace"))
    for name in ("RideHD.exe", "RideHD.pck"):
        if not (player / name).stat().st_size:
            raise SystemExit(f"Empty Godot export: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New .zip path")
    parser.add_argument("--bin", type=Path, default=ROOT / "build/x64/release/bin")
    parser.add_argument("--godot", default="godot", help="Godot 4.8 editor executable")
    parser.add_argument("--template", type=Path, help="Optional windows_release_x86_64.exe template")
    parser.add_argument("--runtime-licenses", type=Path, help="Toolchain license directory")
    args = parser.parse_args()
    if args.output.exists():
        parser.error(f"Output already exists: {args.output}")
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        player = work / "RideHD"
        licenses = player / "licenses"
        licenses.mkdir(parents=True)
        shutil.copyfile(args.bin / "rr95.exe", player / "RideClassic.exe")
        shutil.copyfile(args.bin / "SDL3.dll", player / "SDL3.dll")
        export_hd(args.godot, args.template, work, player)
        shutil.copytree(ROOT / "assets/rr95data", player / "rr95data", ignore=IGNORE)
        for name in ("GODOT_LICENSE.txt", "GODOT_COPYRIGHT.txt", "SDL-LICENSE.txt"):
            shutil.copyfile(ROOT / "mac" / name, licenses / name)
        shutil.copyfile(ROOT / "LICENSE", licenses / "rr95.txt")
        shutil.copyfile(ROOT / "src/game/jpeg/README", licenses / "IJG.txt")
        for name in ("LICENSE.txt", "NOTICE.txt"):
            shutil.copyfile(ROOT / "third_party/dr_mp3" / name, licenses / ("dr_mp3-" + name))
        if args.runtime_licenses:
            shutil.copytree(args.runtime_licenses, licenses / "runtime", ignore=IGNORE)
        guide = (ROOT / "assets/release/Windows操作说明.txt").read_text(encoding="utf-8")
        (player / "操作说明.txt").write_text(guide, encoding="utf-8-sig", newline="\r\n")
        with zipfile.ZipFile(args.output, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as package:
            for path in sorted(player.rglob("*")):
                if path.is_file():
                    package.write(path, path.relative_to(work).as_posix())
    print(args.output)


if __name__ == "__main__":
    main()

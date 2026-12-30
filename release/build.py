#!/usr/bin/env python3
"""Builds dist/Wuber_MapGroups-<version>.zip for CurseForge. The version comes from the .toc."""
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "Wuber_MapGroups"
DOCS = ["README.md", "CHANGELOG.md", "LICENSE"]

toc = (ROOT / f"{NAME}.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version: *(\S+)", toc, re.M).group(1)
code = [line.strip().replace("\\", "/") for line in toc.splitlines() if line.strip() and not line.startswith("#")]

if f"## {version}\n" not in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8"):
    raise SystemExit(f"CHANGELOG.md has no entry for {version}")

out = ROOT / "dist" / f"{NAME}-{version}.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for name in [f"{NAME}.toc", *code, *DOCS]:
        z.write(ROOT / name, f"{NAME}/{name}")
print(out)

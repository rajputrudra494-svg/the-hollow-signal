"""Force correct 3D import settings on texture .import files.

Godot only auto-detects "used in 3D" when a texture is first seen by the
editor inside a 3D material; textures referenced by script-written .tres files
otherwise stay lossless with no mipmaps (slow, shimmering, ~4x the VRAM).
This sets: VRAM compression, mipmaps, normal-map mode for *_normal.png, and
keeps alpha atlases sharp. Run after adding textures, then re-import.

Usage: python -I tools/set_texture_imports.py game/assets/textures/vs0
"""
import os
import re
import sys


def patch(path: str) -> bool:
    name = os.path.basename(path)[: -len(".import")]
    with open(path, encoding="utf-8") as f:
        text = f.read()
    is_normal = name.endswith("_normal.png")
    is_2d = name in ("emblem.png",)          # UI / calibration: keep lossless
    wanted = {
        "compress/mode": "0" if is_2d else "2",
        "mipmaps/generate": "false" if is_2d else "true",
        "compress/normal_map": "1" if is_normal else "0",
        "detect_3d/compress_to": "0",
        "compress/high_quality": "false",
    }
    new = text
    for key, value in wanted.items():
        new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
    if new != text:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(new)
        return True
    return False


def main() -> int:
    folder = sys.argv[1] if len(sys.argv) > 1 else "game/assets/textures/vs0"
    changed = [f for f in sorted(os.listdir(folder)) if f.endswith(".png.import") and patch(os.path.join(folder, f))]
    print(f"patched {len(changed)} import files in {folder}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

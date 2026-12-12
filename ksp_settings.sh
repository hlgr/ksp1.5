#!/usr/bin/env bash
set -euo pipefail

exec python3 - "$@" <<'PYTHON'
"""Apply the tested graphics settings to a KSP-generated settings.cfg."""

import argparse
import os
from pathlib import Path
import re
import stat
import tempfile


def apply_graphics(path):
    path = path.resolve(strict=True)
    original = path.read_bytes()
    updated = original
    settings = {
        b"SCREEN_RESOLUTION_WIDTH": b"1920",
        b"SCREEN_RESOLUTION_HEIGHT": b"1200",
        b"FULLSCREEN": b"True",
        b"UI_SCALE": b"1.5",
        b"TEXTURE_QUALITY": b"0",
        b"ANTI_ALIASING": b"1",
        b"FRAMERATE_LIMIT": b"120",
    }
    for key, value in settings.items():
        updated, count = re.subn(
            rb"^(" + key + rb"[ \t]*=[ \t]*)[^\r\n]*",
            lambda match: match[1] + value,
            updated,
            flags=re.MULTILINE,
        )
        if count != 1:
            raise ValueError(f"Expected one {key.decode()} entry, found {count}")

    # KSP writes the active preset as the first entry in its TERRAIN node.
    updated, count = re.subn(
        rb"^(TERRAIN[ \t]*\r?\n\{[ \t]*\r?\n[ \t]+preset[ \t]*=[ \t]*)[^\r\n]*",
        rb"\g<1>High",
        updated,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise ValueError(f"Expected one TERRAIN preset, found {count}")
    if updated == original:
        return

    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
        temporary = Path(output.name)
        try:
            output.write(updated)
            output.flush()
            os.fchmod(output.fileno(), stat.S_IMODE(path.stat().st_mode))
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(prog="ksp_settings.sh", description=__doc__)
    parser.add_argument(
        "settings",
        type=Path,
        nargs="?",
        default=Path.home() / ".local/share/ksp15/game/settings.cfg",
        help="Path to settings.cfg (close KSP before running)",
    )
    args = parser.parse_args()
    try:
        apply_graphics(args.settings)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Could not apply graphics settings: {error}\n")
    print(f"Graphics settings ready in {args.settings}")
PYTHON

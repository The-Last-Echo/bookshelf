#!/usr/bin/env python3
"""Extract one dated Keep a Changelog version section."""

import re
import sys
from pathlib import Path


VERSION_PATTERN = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+")


def extract_release_notes(version: str, changelog: str) -> str:
    if VERSION_PATTERN.fullmatch(version) is None:
        raise ValueError(f"Invalid release version: {version!r}; expected X.Y.Z.")

    lines = changelog.splitlines()
    heading_pattern = re.compile(rf"^## \[{re.escape(version)}\](?: - .*)?$")
    headings = [index for index, line in enumerate(lines) if heading_pattern.fullmatch(line)]
    if not headings:
        raise ValueError(f"CHANGELOG.md has no section for [{version}].")
    if len(headings) > 1:
        raise ValueError(f"CHANGELOG.md has multiple sections for [{version}].")

    start = headings[0]
    end = next(
        (index for index in range(start + 1, len(lines)) if re.match(r"^## ", lines[index])),
        len(lines),
    )
    return "\n".join(lines[start:end]).strip() + "\n"


def main() -> int:
    if len(sys.argv) != 3:
        print(
            f"Usage: {Path(sys.argv[0]).name} VERSION CHANGELOG.md",
            file=sys.stderr,
        )
        return 2
    try:
        notes = extract_release_notes(sys.argv[1], Path(sys.argv[2]).read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    sys.stdout.write(notes)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

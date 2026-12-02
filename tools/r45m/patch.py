"""Run 45 lane M: a scripted edit that replaces at ONE site (Run 22 lesson 1) and keeps the file's own line endings.
    from patch import patch
    patch("game/enemies/ichor_enemy.gd", [(old, new), ...])      # every `old` must occur exactly once, else nothing is written
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def patch(rel: str, pairs: list[tuple[str, str]]) -> None:
    p = ROOT / rel
    raw = p.read_bytes().decode("utf-8")
    crlf = "\r\n" in raw
    s = raw.replace("\r\n", "\n")
    for old, new in pairs:
        n = s.count(old)
        assert n == 1, f"{rel}: expected 1 site, found {n} for: {old[:80]!r}"
        s = s.replace(old, new)
    if crlf:
        s = s.replace("\n", "\r\n")
    p.write_bytes(s.encode("utf-8"))
    print("patched", rel, len(pairs), "sites")

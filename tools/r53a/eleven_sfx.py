#!/usr/bin/env python3
"""Run 53 lead (for lane A; GG 26 Nov 23:00: "use eleven labs API for sound effects"): one ElevenLabs sound-effect generation to a file.

  python tools/r53a/eleven_sfx.py --text="soft boot step on packed snow, close, dry" --out=audio/r53/foley/step_snow_01.mp3 [--secs=0.6] [--influence=0.5]
  python tools/r53a/eleven_sfx.py --check        (prints whether a key is available; never the key)

The key: ELEVENLABS_API_KEY from this process's environment, else the Windows user environment (HKCU\\Environment). It is NEVER printed,
logged or written anywhere (CLAUDE.md guardrail). No key = exit 3 with "NO KEY": use a CC0 or synthesized sound instead and say so.
Each success appends one line to docs/elevenlabs_log_r53.md (time, out, secs, prompt; never the key). Exit 0 = the file is written.
"""
from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LOG = ROOT / "docs" / "elevenlabs_log_r53.md"
URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"


def _key() -> str:
    k = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if k:
        return k
    if sys.platform == "win32":
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                v, _t = winreg.QueryValueEx(h, "ELEVENLABS_API_KEY")
                return str(v).strip()
        except OSError:
            return ""
    return ""


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    key = _key()
    if "--check" in sys.argv:
        print("KEY AVAILABLE" if key else "NO KEY")
        return 0 if key else 3
    if not key:
        print("NO KEY: ELEVENLABS_API_KEY is not set (process or user environment); use a CC0 / synthesized sound")
        return 3
    text = args.get("text", "").strip()
    out = args.get("out", "").strip()
    if not text or not out:
        print(__doc__)
        return 64
    body: dict = {"text": text, "prompt_influence": float(args.get("influence", "0.5"))}
    if args.get("secs"):
        body["duration_seconds"] = max(0.5, min(22.0, float(args["secs"])))
    req = urllib.request.Request(URL, data=json.dumps(body).encode("utf-8"), method="POST",
                                 headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
    except urllib.error.HTTPError as e:
        msg = e.read()[:300].decode("utf-8", "replace")
        print(f"HTTP {e.code}: {msg}")
        return 2
    except (urllib.error.URLError, TimeoutError) as e:
        print(f"NETWORK: {e}")
        return 2
    p = (ROOT / out) if not Path(out).is_absolute() else Path(out)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_bytes(data)
    if not LOG.exists():
        LOG.write_text("# ElevenLabs sound-effect log (Run 53, lane A)\n\nTime | file | seconds | prompt | kept?\n---|---|---|---|---\n", encoding="utf-8")
    with LOG.open("a", encoding="utf-8", newline="\n") as f:
        f.write(f"{time.strftime('%H:%M')} | {out} | {body.get('duration_seconds', 'auto')} | {text} | ?\n")
    print(f"OK {out} {len(data)} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

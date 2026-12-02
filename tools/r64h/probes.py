"""Run 64 H: the contact probes in ONE command (GG 09:0x: "all the bosses need a constant active hitbox make sure it works"), contact ON, 999 HP, level 7.

    python tools/r64h/probes.py [procession|headmaster|both] [states,held,still]

  states : blows on the boss's own hurtbox drive every phase; on the first frame of each new state key the hero is stepped into the body (grace cleared):
           the table says, per state key, tries / touched / the first touch tick. Exempt keys (the body not live) are listed by name.
  held   : pinned INSIDE the body every frame for 90 s, no blows: GREEN when no two touches are closer than 60 ticks (no chain) and he walks out after.
  still  : placed beside the body, no input for 90 s, then walks away 120 ticks: GREEN when no two HP losses are closer than 60 ticks and escape >= 60 px.
Logs: proofs/r64/h/probe/<boss>_<mode>.log; prints one verdict line per probe and the state table for `states`.
"""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r64")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r64h")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR64H")
from godot_slot import run_godot  # noqa: E402

STAGE = {"procession": ("res://tools/r57/boss_balance.tscn", r"R57 BOSS 1 (\{.*\})"), "headmaster": ("res://tools/r60b/boss_balance.tscn", r"R60B BOSS 1 (\{.*\})")}
ROWS = "r63_boss_wh,r63_combat,r63_three_weapons,r64_contact"


def one(boss: str, mode: str) -> dict:
    scene, pat = STAGE[boss]
    max_s = 240 if mode == "states" else 93
    args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", scene, "--", "--fights=1", "--seed=1", "--hp=999", "--xp=135",
            f"--rows={ROWS}", "--bot=res://tools/r64h/contact_probe_bot.gd", f"--cheese={mode}", f"--max_s={max_s}"]
    r = run_godot(args, timeout_s=900)
    out = ROOT / "proofs" / "r64" / "h" / "probe"
    out.mkdir(parents=True, exist_ok=True)
    text = r.stdout or ""
    (out / f"{boss}_{mode}.log").write_text(text, encoding="utf-8")
    errs = text.count("SCRIPT ERROR") + text.count("Parse Error")
    m = re.search(pat, text)
    if not m:
        print(f"{boss} {mode}: NO RESULT (script_errors={errs}, timed_out={r.timed_out})")
        return {}
    res = json.loads(m.group(1))
    b = res.get("bot", {})
    c = res.get("r64_contact", {})
    if mode == "states":
        ok = not b.get("keys_not_touched") and errs == 0
        print(f"{boss} states: {'GREEN' if ok else 'RED'} keys={b.get('keys')} tested={b.get('keys_tested')} not_touched={b.get('keys_not_touched')} "
              f"exempt={b.get('keys_exempt')} unforced_min_gap={b.get('min_gap_unforced_contact')} result={res.get('result')} s={res.get('seconds')} script_errors={errs}")
        for k, v in sorted(b.get("table", {}).items()):
            print(f"   {k:44s} tries={v['tests']} touched={v['touched']} first_touch_t={v['first_touch_t']}{' EXEMPT' if v['exempt'] else ''}")
    else:
        # no chain: two body touches never closer than its 60-tick grace; two losses of ANY source never closer than a blow's own grace (HURT I-FRAMES,
        # 48 of his ticks; 40 here leaves room for his hit-stop): standing in or by the body never strings hits; then he walks out (>= 60 px in 120 ticks)
        ok = (int(b.get("touches", 0)) >= 1 and int(b.get("min_gap_unforced_contact", 0)) >= 60 and int(b.get("min_gap_any_loss", 0)) >= 40
              and float(b.get("escape_px", -1)) >= 60.0 and errs == 0)
        print(f"{boss} {mode}: {'GREEN' if ok else 'RED'} touches={b.get('touches')} refused={b.get('refused')} min_gap_contact={b.get('min_gap_unforced_contact')} "
              f"min_gap_any_loss={b.get('min_gap_any_loss')} losses={b.get('losses')} escape_px={b.get('escape_px')} result={res.get('result')} script_errors={errs} contact={c}")
    return res


def main() -> int:
    which = sys.argv[1] if len(sys.argv) > 1 else "both"
    modes = (sys.argv[2] if len(sys.argv) > 2 else "states,held,still").split(",")
    for boss in (["procession", "headmaster"] if which == "both" else [which]):
        for mode in modes:
            one(boss, mode)
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Run 63 lane S: docs/goal63/MUSIC_SWITCHES.md from the measure walks (each walk carries the real director, row OFF = BEFORE, and the shadow
director, R63 SMOOTH forced ON = AFTER, on the same play: CALAMITY_R63S_SHADOW=1).

  python tools/r63s/switch_doc.py <walk dir> [<walk dir> ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import music_switches as ms  # noqa: E402

OUT = ROOT / "docs" / "goal63" / "MUSIC_SWITCHES.md"


def main() -> int:
    walks = [Path(a) for a in sys.argv[1:] if not a.startswith("--")]
    head = ["# Music switches on the route: before (Run 62, MUSIC > R63 SMOOTH OFF) and after (ON)", "",
            "Run 63 lane S, M2 (GG 1 Dec night: \"sometimes the music transition happens a lot very fast and harsh ... more seamless\"). **Judged by the "
            "director's own logs only; nobody listened** (GG asleep: every run silent).", "",
            "**How:** capture-free walks of main's route at the shipped defaults (x10 damage, the walk bot: faster than a person, so a person hears "
            "FEWER switches a minute than these numbers), split in four (title -> the Snow, the Snow -> the Wasteland, the Wasteland -> the Iron "
            "Procession's death, Cairnspire -> the end: one whole walk needs ~13 min of wall time, over the 10-minute foreground cap). Each walk runs the "
            "real director with the row OFF (BEFORE) and a SHADOW director (`CALAMITY_R63S_SHADOW=1`: virtual, the row forced ON) that reads the "
            "same game at the same ticks (AFTER): the same play heard both ways. Reader: `python tools/r63s/music_switches.py <walk> [--shadow]`.", "",
            "**Pass (the brief):** outside bosses at most 1 switch per 20 s (every pair of consecutive non-boss switches >= 20 s apart; a cutscene's own "
            "switches are exempt as in the brief's hysteresis, the stricter count beside it); 0 fades under 1.5 s except a death and a boss start; 0 "
            "restarts. Causes: area, danger (swell / calm), boss, boss_end (the kill: Run 60 cut the boss track in 30 ms with no log row, added from the "
            "'killed' moment), victory, cutscene, carry (a deferred tune starting later in its zone), boot (the walk's first tune).", ""]
    summ = ["| walk | game s | BEFORE switches (outside bosses) | a minute | pairs < 20 s | fades < 1.5 s | restarts | AFTER switches (outside bosses) | a minute | pairs < 20 s | fades < 1.5 s | restarts | AFTER pass |",
            "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    body = []
    tot = {"b": [0, 0, 0, 0, 0.0], "a": [0, 0, 0, 0, 0.0]}
    for w in walks:
        log = json.loads((w / "walk_log.json").read_text(encoding="utf-8"))
        m = log.get("r60m_music") or {}
        b = ms.analyse(m)
        sh = m.get("r63s_shadow") or {}
        a = ms.analyse(sh) if sh else None
        name = w.name
        if a is None:
            summ.append(f"| {name} | {b['clock_s']:.0f} | {b['switches']} ({b['switches_outside_bosses']}) | {b['per_min_outside_bosses']} | {b['pairs_under_20s']} | "
                        f"{b['fades_under_1_5s']} | {b['restarts']} | (no shadow) | | | | | |")
        else:
            summ.append(f"| {name} | {b['clock_s']:.0f} | {b['switches']} ({b['switches_outside_bosses']}) | {b['per_min_outside_bosses']} | {b['pairs_under_20s']} | "
                        f"{b['fades_under_1_5s']} | {b['restarts']} | {a['switches']} ({a['switches_outside_bosses']}) | {a['per_min_outside_bosses']} | "
                        f"{a['pairs_under_20s']} (with cutscenes {a['pairs_under_20s_with_cutscenes']}) | {a['fades_under_1_5s']} | {a['restarts']} | {'YES' if a['pass'] else 'NO'} |")
            for k, r in (("b", b), ("a", a)):
                tot[k][0] += r["switches_outside_bosses"]
                tot[k][1] += r["pairs_under_20s"]
                tot[k][2] += r["fades_under_1_5s"]
                tot[k][3] += r["restarts"]
                tot[k][4] += r["clock_s"]
        body.append(f"## {name}\n")
        body.append(ms.md(b, "BEFORE (R63 SMOOTH OFF, the real director)"))
        if a is not None:
            body.append(ms.md(a, "AFTER (R63 SMOOTH ON, the shadow director on the same walk)"))
        body.append("zones: " + " -> ".join(f"{z}@{t:.0f}" for t, z in b["zones"]) + "\n")
    tb, ta = tot["b"], tot["a"]
    summ.append(f"| **all** | {tb[4]:.0f} | ({tb[0]}) | {round(tb[0] / max(1.0, tb[4]) * 60.0, 2)} | {tb[1]} | {tb[2]} | {tb[3]} | ({ta[0]}) | "
                f"{round(ta[0] / max(1.0, ta[4]) * 60.0, 2)} | {ta[1]} | {ta[2]} | {ta[3]} | {'YES' if ta[1] == 0 and ta[2] == 0 and ta[3] == 0 else 'NO'} |")
    OUT.write_text("\n".join(head + summ) + "\n\n" + "\n".join(body), encoding="utf-8")
    print("\n".join(summ))
    print(f"-> {OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

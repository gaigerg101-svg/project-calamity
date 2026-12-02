#!/usr/bin/env python3
"""Run 63 lane S (M2, MUSIC > R63 SMOOTH): every music switch of a walk, with its cause, and the brief's pass.

  python tools/r63s/music_switches.py <walk dir or walk_log.json> [--json] [--md]

Reads walk_log.json "r60m_music" (the director's track_log / zone_log / moments). A SWITCH is a change of the tune he hears:
  * a bed / overlay / moment track starting (start, resume, loop_start), a "silence" (the bed goes to ambience)
  * a danger swell or calm (the danger song's own silent "start" beside the explore song is not heard: not a switch)
  * NOT a loop seam ("loop": the same tune crossfading into its own loop start) and not an "end"
Causes: area (a zone change in the last 0.5 s), danger, boss (a boss track starts / a fight's moments), death (the game-over track),
victory (a boss's end), overlay (shrine / exam), cutscene (a zone whose xfade kind is cutscene), carry (a deferred area tune starting
later in its zone), other.
Pass (docs/kickoff/V3_RUN_63_SOUND_MUSIC.md M2):
  * outside bosses at most 1 switch per 20 s (every pair of consecutive non-boss switches >= 20 s apart)
  * 0 fades shorter than 1.5 s except a death and a boss start
  * 0 restarts (a bed or danger tune started from its top / loop start after it was heard; a boss track after a death and a moment's
    one-shot are listed apart)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MOMENT_TRACKS = {"ost_12_choice", "ost_32_victory", "ost_13_game_over"}
BOSS_ZONES = {"forest_boss", "snow_boss", "wasteland_boss", "final_boss"}
WINDOW_S = 20.0
MIN_FADE_S = 1.5


def zones_spec() -> dict:
    ost = json.loads((ROOT / "data" / "music" / "ost.json").read_text(encoding="utf-8"))
    zones = {k: dict(v) for k, v in ost["zones"].items()}
    for blk in ("r61", "r63"):
        for z, over in ((ost.get(blk, {}) or {}).get("zones", {}) or {}).items():
            zones[z] = {**zones.get(z, {}), **over}
    return zones, ost


def analyse(m: dict) -> dict:
    zones, ost = zones_spec()
    danger_tracks = {str(v.get("danger", "")) for v in zones.values() if v.get("danger")}
    oneshot_tracks = {str(v.get("track", "")) for v in zones.values() if v.get("one_shot") and v.get("track")}
    boss_tracks = {str(v.get("boss", "")) for v in zones.values() if v.get("boss")}
    over_tracks = set()
    for blk in ("r61", "r63"):
        for o in ((ost.get(blk, {}) or {}).get("over", {}) or {}).values():
            if o.get("track"):
                over_tracks.add(str(o["track"]))
    tl = m.get("track_log", [])
    zl = m.get("zone_log", [])
    moments = []
    for s in m.get("moments", []):
        if "@" in s:
            what, t = s.rsplit("@", 1)
            try:
                moments.append((float(t), what))
            except ValueError:
                pass
    heard = None  # the tune he hears now
    seen: set = set()
    last_death = -1e9
    rows = []
    for e in tl:
        t, tr, how, z, xs = float(e["t"]), str(e.get("track", "")), str(e.get("how", "")), str(e.get("zone", "")), float(e.get("xfade", 0.0))
        if how in ("loop", "end"):
            continue
        for mt, what in moments:
            if what == "death" and mt <= t:
                last_death = max(last_death, mt)
        if tr in danger_tracks and how in ("start", "resume", "loop_start"):
            continue  # the danger song starts silent beside the explore song; its swell is the switch
        zone_changed = any(abs(float(zz["t"]) - t) <= 0.5 and float(zz["t"]) <= t + 0.01 for zz in zl)
        spec = zones.get(z, {})
        ended = any(what in ("killed", "spared", "defeated") and abs(mt - t) <= 0.6 for mt, what in moments)
        if not rows and heard is None and t < 1.0:
            cause = "boot"  # the game's first tune fading in from nothing at launch: not a switch between two tunes
        elif how == "silence" and z in BOSS_ZONES and ended:
            cause = "boss_end"  # the boss track falls at the kill (R63 SMOOTH logs it; Run 60 cut it in 30 ms unlogged: see the synthetic rows)
        elif heard in oneshot_tracks and how not in ("swell", "calm"):
            cause = "cutscene"  # the place's tune back after a cutscene's one-shot (the waking): the cutscene's own end
        elif how in ("swell", "calm"):
            cause = "danger"
        elif tr in boss_tracks:
            cause = "boss"
        elif tr == "ost_13_game_over":
            cause = "death"
        elif tr in MOMENT_TRACKS:
            cause = "victory" if tr == "ost_32_victory" else "boss"
        elif tr in over_tracks and how != "silence":
            cause = "overlay"
        elif spec.get("xfade") == "cutscene" and zone_changed:
            cause = "cutscene"
        elif zone_changed:
            cause = "area"
        else:
            cause = "carry"  # a deferred tune starting later in its zone (min_stay), a victory's return, a fade-in after quiet_s
        to = "(ambience)" if how == "silence" else tr
        if how == "calm":
            frm, to = (heard or ""), tr
        else:
            frm = heard or "(ambience)"
        restart = False
        if how in ("start", "loop_start") and tr and tr not in MOMENT_TRACKS:
            if tr in seen and not (tr in boss_tracks and last_death > -1e8):
                restart = True
            seen.add(tr)
        elif how in ("resume", "swell") and tr:
            seen.add(tr)
        in_boss = z in BOSS_ZONES and (cause in ("boss", "victory", "death", "boss_end") or tr in boss_tracks)
        rows.append({"t": t, "zone": z, "how": how, "from": frm, "to": to, "fade": xs, "cause": cause, "restart": restart, "boss": in_boss})
        heard = None if how == "silence" else (tr if how != "calm" else tr)
    # Run 60's kill: the boss track cut in 30 ms with no track_log row (music_ost.gd _on_boss_result); a kill with no logged fall gets its row here
    for mt, what in moments:
        if what in ("killed", "defeated") and not any(r["cause"] == "boss_end" and abs(r["t"] - mt) <= 0.6 for r in rows):
            zz = [z2 for z2 in zl if float(z2["t"]) <= mt + 0.01]
            zname = str(zz[-1]["zone"]) if zz else ""
            rows.append({"t": mt, "zone": zname, "how": "cut", "from": "(boss track)", "to": "(ambience)", "fade": 0.03, "cause": "boss_end",
                         "restart": False, "boss": True})
    rows.sort(key=lambda r: r["t"])
    # pass
    out_rows = [r for r in rows if not r["boss"] and r["cause"] not in ("death", "boot")]
    close = []
    strict = 0  # the same pairs counting a cutscene's switches too (the brief exempts a cutscene from the hysteresis)
    for a, b in zip(out_rows, out_rows[1:]):
        if b["t"] - a["t"] < WINDOW_S - 1e-6:
            strict += 1
            if a["cause"] != "cutscene" and b["cause"] != "cutscene":
                close.append((a, b))
    short = [r for r in rows if r["fade"] < MIN_FADE_S - 1e-6 and r["cause"] not in ("death", "boot") and not (r["cause"] == "boss" and r["how"] in ("start", "resume", "loop_start"))]
    restarts = [r for r in rows if r["restart"]]
    clock = float(m.get("clock_s", 0.0) or 0.0)
    return {"rows": rows, "switches": len(rows), "switches_outside_bosses": len(out_rows), "pairs_under_20s": len(close), "close": close,
            "pairs_under_20s_with_cutscenes": strict,
            "fades_under_1_5s": len(short), "short": short, "restarts": len(restarts), "restart_rows": restarts, "clock_s": clock,
            "per_min_outside_bosses": round(len(out_rows) / max(1.0, clock) * 60.0, 2),
            "zones": [(float(z["t"]), z["zone"]) for z in zl], "moments": m.get("moments", []),
            "pass": len(close) == 0 and len(short) == 0 and len(restarts) == 0}


def md(res: dict, title: str) -> str:
    lines = [f"### {title}", "", f"clock {res['clock_s']:.1f} s | switches {res['switches']} (outside bosses {res['switches_outside_bosses']}, "
             f"{res['per_min_outside_bosses']} a minute) | pairs < 20 s apart {res['pairs_under_20s']} (with cutscenes {res['pairs_under_20s_with_cutscenes']}) | fades < 1.5 s (not death / boss start) "
             f"{res['fades_under_1_5s']} | restarts {res['restarts']} | PASS {'YES' if res['pass'] else 'NO'}", "",
             "| t (s) | zone | how | from | to | fade (s) | cause | flags |", "|---|---|---|---|---|---|---|---|"]
    close_ts = {id(b) for _, b in res["close"]}
    short_ids = {id(r) for r in res["short"]}
    for r in res["rows"]:
        flags = []
        if id(r) in close_ts:
            flags.append("<20s")
        if id(r) in short_ids:
            flags.append("SHORT")
        if r["restart"]:
            flags.append("RESTART")
        if r["boss"]:
            flags.append("boss")
        lines.append(f"| {r['t']:.1f} | {r['zone']} | {r['how']} | {r['from']} | {r['to']} | {r['fade']:.2f} | {r['cause']} | {' '.join(flags)} |")
    return "\n".join(lines) + "\n"


def main() -> int:
    p = Path(sys.argv[1])
    if p.is_dir():
        p = p / "walk_log.json"
    log = json.loads(p.read_text(encoding="utf-8"))
    m = log.get("r60m_music") or log
    if "--shadow" in sys.argv:
        m = m.get("r63s_shadow") or {}  # the same walk heard by the shadow director (R63 SMOOTH forced ON; CALAMITY_R63S_SHADOW=1)
        if not m:
            print("no shadow record in this walk")
            return 2
    res = analyse(m)
    if "--json" in sys.argv:
        slim = {k: v for k, v in res.items() if k not in ("close", "short")}
        print(json.dumps(slim, indent=1))
    elif "--md" in sys.argv:
        print(md(res, str(p.parent.name)))
    else:
        print(md(res, str(p.parent.name)))
        print("zones:", " -> ".join(f"{z}@{t:.0f}" for t, z in res["zones"]))
    return 0 if res["pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Run 60 O (M11): the first five minutes' STOPWATCH. Stamps the beats M1-M9 from ONE person-paced film / event log from NEW GAME and
prints the brief's table (docs/kickoff/V3_RUN_60.md, "The acceptance list"), beat by beat against its target.

  python tools/r60o/stopwatch.py <film dir | events.jsonl | walk_log.json> [--md=<out.md>] [--json=<out.json>] [--label=<name>]
  python tools/r60o/stopwatch.py <film A> --vs=<film B>        # two columns (today beside the baseline)

What it reads (in this order of trust):
  1. `events.jsonl` (tools/r60o/first5.gd, the person-paced player from NEW GAME): one JSON object a line, {"t": <s since the NEW GAME
     press>, "ev": <name>, ...}. Names: new_game, control (on: 0|1), scene (id), gate_open (room, index), hit (victim, kind: target |
     enemy | seren | other), danger (kind, answered: 0|1, how: dodge | parry | hurt), spar_start, spar_end, wow (what), pick (class),
     goal (text), mana_max (v), hitfeel ({flash, hitstop, knock_px, cam_px, spark}), still (file), launch (first_frame_s, title_s).
  2. `walk_log.json` (tools/bots/walkthrough.gd, e.g. the lead's baseline in proofs/r60/baseline/): its "timeline" [{"t", "what"}]:
     "enter <ctx>" lines and "line <id>" lines; the walk's t starts at its own launch, so the NEW GAME press is the first
     "enter story:" / "enter title:go" line. Beats the notes do not carry print "-" (not in the film), never a guess.
  3. a film dir: events.jsonl or walk_log.json inside it (the first found, then its subfolders).

Exit 0 always (a reading, not a gate); the table says GREEN / RED per row.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

# (row, beat, target text, key in the stamps, limit seconds or None, how the value is judged)
ROWS: list[tuple[str, str, str, str, float | None]] = [
    ("M1", "launch -> title drawn (exe)", "<= 8 s first frame, <= 12 s title", "launch_title", 12.0),
    ("M2", "NEW GAME -> first control", "<= 8 s", "first_control", 8.0),
    ("M3", "NEW GAME -> the yard's first gate open", "<= 45 s", "gate1_open", 45.0),
    ("M3b", "longest wait without control, first control -> the first gate", "<= 6 s", "longest_wait", 6.0),
    ("i", "longest wait without control in the film (a cutscene counts)", "(read)", "longest_any", None),
    ("M4", "first attack landed on a target", "<= 90 s", "first_attack", 90.0),
    ("M5", "first LIVING enemy hit", "<= 120 s", "first_enemy", 120.0),
    ("M6", "first danger answered", "<= 150 s", "first_danger", 150.0),
    ("M7", "the spar starts", "<= 3:30 (210 s)", "spar_start", 210.0),
    ("M7b", "the first wow (drawn moment)", "<= 4:30 (270 s)", "wow", 270.0),
    ("M8", "hit feel on the first enemy", "flash, hit-stop >= 3, spark, knock >= 6 px, cam <= 2 px", "hitfeel", None),
    ("M9", "at 5:00 one goal on screen", "a goal plate / the road's light", "goal_at_300", None),
    ("M9b", "max mana flips unseen", "0 unseen flips", "mana_flips", None),
]


def _fmt(s: float | None) -> str:
    if s is None:
        return "-"
    m = int(s // 60)
    return "%d:%04.1f (%.1f s)" % (m, s - m * 60, s)


def _find(p: Path) -> Path | None:
    if p.is_file():
        return p
    for name in ("events.jsonl", "walk_log.json"):
        hits = sorted(p.rglob(name))
        if hits:
            return hits[0]
    return None


LEAD_NAMES: dict[str, dict] = {  # the lead's baseline probe (`_r60_probe`, proofs/r60/baseline/events.jsonl): "event" names -> ours
    "first_control": {"ev": "control", "on": 1},
    "control_on": {"ev": "control", "on": 1},
    "control_off": {"ev": "control", "on": 0},
    "first_attack_landed": {"ev": "hit", "kind": "target"},
    "first_living_enemy_hit": {"ev": "hit", "kind": "enemy"},
    "first_danger_answered": {"ev": "danger", "answered": 1, "kind": "?", "how": "?"},
    "spar_start": {"ev": "spar_start"},
    "spar_end": {"ev": "spar_end"},
    "desire_wakes": {"ev": "wow", "what": "Desire wakes"},
    "class_pick": {"ev": "pick"},
    "new_game": {"ev": "new_game"},
}


def _norm(o: dict) -> dict | None:
    """One line of either format -> ours ({"t", "ev", ...}); None when it carries no time."""
    if o.get("t") is None:
        return None
    if "ev" in o:
        return o
    name = str(o.get("event", ""))
    if not name:
        return None
    out: dict = {"t": float(o["t"])}
    if name in LEAD_NAMES:
        out.update(LEAD_NAMES[name])
    elif name.startswith("gate_open:"):
        out.update({"ev": "gate_open", "room": name.split(":", 1)[1]})
    elif name.startswith("scene:"):
        c = name.split(":", 1)[1]
        out.update({"ev": "scene", "id": c})
        if c.startswith("story:training"):
            return [out, {"t": out["t"], "ev": "yard"}]  # type: ignore[return-value]
    elif name.startswith("line_"):
        out.update({"ev": name, "id": o.get("id", "")})
    else:
        out.update({"ev": name})
    for k, v in o.items():
        if k not in ("t", "event") and k not in out:
            out[k] = v
    return out


def read_events(f: Path) -> list[dict]:
    evs: list[dict] = []
    for ln in f.read_text(encoding="utf-8", errors="replace").splitlines():
        ln = ln.strip()
        if not ln:
            continue
        try:
            o = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if not isinstance(o, dict):
            continue
        n = _norm(o)
        if isinstance(n, list):
            evs.extend(n)
        elif n is not None:
            evs.append(n)
    evs.sort(key=lambda o: float(o["t"]))
    return evs


def from_walk_log(f: Path) -> list[dict]:
    """A walk's timeline -> events. The walk's clock starts at launch: t0 = the first story / title:go entry (the NEW GAME press)."""
    d = json.loads(f.read_text(encoding="utf-8", errors="replace"))
    tl = d.get("timeline", [])
    t0: float | None = None
    evs: list[dict] = []
    for o in tl:
        w = str(o.get("what", ""))
        t = float(o.get("t", 0.0))
        if t0 is None and (w.startswith("enter story:") or w.startswith("enter title:go") or w.startswith("new_game")):
            t0 = t
            evs.append({"t": 0.0, "ev": "new_game"})
        if t0 is None:
            continue
        rt = round(t - t0, 2)
        if w.startswith("enter "):
            c = w[6:]
            evs.append({"t": rt, "ev": "scene", "id": c})
            if c.startswith("story:training") or c.startswith("story:tutorial"):
                evs.append({"t": rt, "ev": "yard"})
        elif w.startswith("line "):
            evs.append({"t": rt, "ev": "line", "id": w[5:]})
        elif w.startswith("R60O "):  # first5.gd notes inside a walk (the same names as events.jsonl)
            try:
                o2 = json.loads(w[5:])
                o2["t"] = rt
                evs.append(o2)
            except json.JSONDecodeError:
                pass
        elif "lesson" in w and "R58T" in w:
            evs.append({"t": rt, "ev": "lesson_note", "what": w})
        elif w.startswith("hand "):
            evs.append({"t": rt, "ev": "hand", "what": w})
    return evs


def stamps(evs: list[dict]) -> dict:
    """The beats in seconds from the NEW GAME press (None = not in the film)."""
    s: dict = {k: None for _, _, _, k, _ in ROWS}
    s["notes"] = []
    t_end = max([float(e["t"]) for e in evs], default=0.0)
    s["film_s"] = t_end
    # control: spans with control off after the first control
    ctl_on: bool | None = None
    off_since: float | None = None
    longest = 0.0
    longest_at = None
    for e in evs:
        ev = str(e["ev"])
        t = float(e["t"])
        if ev == "launch":
            s["launch_title"] = e.get("title_s")
            s["notes"].append("launch: first frame %s s, title %s s" % (e.get("first_frame_s"), e.get("title_s")))
        elif ev == "control":
            on = bool(int(e.get("on", 0)))
            if on and s["first_control"] is None:
                s["first_control"] = t
            if s["first_control"] is not None:
                if not on and ctl_on is not False:
                    off_since = t
                elif on and off_since is not None:
                    span = t - off_since
                    if span > longest:
                        longest, longest_at = span, (off_since, e.get("why", ""))
                    off_since = None
            ctl_on = on
        elif ev == "gate_open" and s["gate1_open"] is None:
            s["gate1_open"] = t
        elif ev == "hit":
            k = str(e.get("kind", "other"))
            if k in ("target", "trainer") and s["first_attack"] is None:
                s["first_attack"] = t
            if k == "enemy":
                if s["first_attack"] is None:
                    s["first_attack"] = t
                if s["first_enemy"] is None:
                    s["first_enemy"] = t
        elif ev == "danger" and s["first_danger"] is None and int(e.get("answered", 0)) == 1:
            s["first_danger"] = t
            s["notes"].append("first danger: %s answered by %s at %.1f s" % (e.get("kind", "?"), e.get("how", "?"), t))
        elif ev == "spar_start" and s["spar_start"] is None:
            s["spar_start"] = t
        elif ev == "wow" and s["wow"] is None:
            s["wow"] = t
            s["notes"].append("wow: %s" % e.get("what", "?"))
        elif ev == "hitfeel" and s["hitfeel"] is None:
            s["hitfeel"] = e
        elif ev == "goal" and t <= 300.0:
            s["goal_at_300"] = str(e.get("text", "?"))
        elif ev == "goal_clear" and t <= 300.0:
            s["goal_at_300"] = None
    if off_since is not None and s["first_control"] is not None:
        span = t_end - off_since
        if span > longest:
            longest, longest_at = span, (off_since, "to the film's end")
    if s["first_control"] is not None:
        s["longest_any"] = round(longest, 2)
        if longest_at:
            s["notes"].append("longest wait without control in the film: %.1f s from %.1f s %s" % (longest, longest_at[0], longest_at[1]))
        # M3's own window: first control -> the first gate open (the brief: "no wait over 6 s without a control" before the yard's first lesson)
        end = s["gate1_open"] if s["gate1_open"] is not None else t_end
        w_long, on, since = 0.0, True, None
        for e in evs:
            if e["ev"] != "control" or float(e["t"]) < s["first_control"] or float(e["t"]) > end:
                continue
            if not int(e.get("on", 0)) and on:
                since, on = float(e["t"]), False
            elif int(e.get("on", 0)) and not on:
                w_long, on = max(w_long, float(e["t"]) - since), True
        if not on and since is not None:
            w_long = max(w_long, end - since)
        s["longest_wait"] = round(w_long, 2)
    # mana: every change of the max; a flip = a change with no 'mana_shown' event within 1 s
    flips = 0
    shown = [float(e["t"]) for e in evs if e["ev"] == "mana_shown"]
    last = None
    for e in evs:
        if e["ev"] == "mana_max":
            v = float(e.get("v", 0))
            if last is not None and v != last and not any(abs(float(e["t"]) - x) <= 1.0 for x in shown):
                flips += 1
                s["notes"].append("max mana %.0f -> %.0f at %.1f s, nothing shown" % (last, v, float(e["t"])))
            last = v
    s["mana_flips"] = flips if any(e["ev"] == "mana_max" for e in evs) else None
    # the yard's entry (for the paper) and the scenes in order
    scenes = [(float(e["t"]), str(e.get("id", ""))) for e in evs if e["ev"] == "scene"]
    s["scenes"] = scenes
    s["yard"] = next((float(e["t"]) for e in evs if e["ev"] == "yard"), None)
    return s


def judge(key: str, v, limit: float | None) -> str:
    if v is None:
        return "-"
    if key == "hitfeel":
        ok = bool(v.get("flash")) and int(v.get("hitstop", 0)) >= 3 and bool(v.get("spark")) and float(v.get("knock_px", 0)) >= 6 and float(v.get("cam_px", 99)) <= 2 and not bool(v.get("hero_slowed", False))
        return "GREEN" if ok else "RED"
    if key == "goal_at_300":
        return "GREEN" if v else "RED"
    if key == "mana_flips":
        return "GREEN" if int(v) == 0 else "RED"
    if limit is None:
        return "-"
    return "GREEN" if float(v) <= float(limit) else "RED"


def show(key: str, v) -> str:
    if v is None:
        return "-"
    if key == "hitfeel":
        return "flash %s, hit-stop %s, spark %s, knock %s px, cam %s px%s" % (v.get("flash"), v.get("hitstop"), v.get("spark"), v.get("knock_px"), v.get("cam_px"), ", HERO SLOWED" if v.get("hero_slowed") else "")
    if key == "goal_at_300":
        return '"%s"' % v
    if key == "mana_flips":
        return "%d unseen" % int(v)
    if key in ("longest_wait", "longest_any"):
        return "%.1f s" % float(v)
    return _fmt(float(v))


def load(p: Path) -> tuple[dict, Path]:
    f = _find(p)
    if f is None:
        raise SystemExit("stopwatch: no events.jsonl or walk_log.json under %s" % p)
    evs = read_events(f) if f.suffix == ".jsonl" else from_walk_log(f)
    if not any(e["ev"] == "new_game" for e in evs):
        evs.insert(0, {"t": 0.0, "ev": "new_game"})
    return stamps(evs), f


def table(cols: list[tuple[str, dict]]) -> str:
    head = "| # | Beat | Target | " + " | ".join("%s" % n for n, _ in cols) + " |"
    sep = "|---|---|---|" + "---|" * len(cols)
    out = [head, sep]
    green = 0
    judged = 0
    for row, beat, target, key, limit in ROWS:
        cells = []
        for i, (_, s) in enumerate(cols):
            v = s.get(key)
            j = judge(key, v, limit)
            if i == 0 and j != "-":
                judged += 1
                green += 1 if j == "GREEN" else 0
            cells.append("%s %s" % (show(key, v), "" if j == "-" else "**%s**" % j))
        out.append("| %s | %s | %s | %s |" % (row, beat, target, " | ".join(cells)))
    out.append("")
    out.append("Rows judged in '%s': %d, GREEN %d (a '-' = not in that film)." % (cols[0][0], judged, green))
    return "\n".join(out)


def main(argv: list[str]) -> int:
    args = [a for a in argv if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in argv if a.startswith("--") and "=" in a)
    if not args:
        print(__doc__)
        return 0
    s, f = load(Path(args[0]))
    cols = [(opts.get("label", f.parent.name), s)]
    if "vs" in opts:
        s2, f2 = load(Path(opts["vs"]))
        cols.append((f2.parent.name, s2))
    txt = "# Stopwatch (tools/r60o/stopwatch.py): %s\n\nFilm: `%s` (%.1f s from NEW GAME)\n\n" % (cols[0][0], f, s["film_s"]) + table(cols)
    txt += "\n\nScenes: " + ", ".join("%s @%.1f" % (c, t) for t, c in s["scenes"][:24])
    for n in s["notes"]:
        txt += "\n- " + n
    print(txt)
    if "md" in opts:
        Path(opts["md"]).write_text(txt + "\n", encoding="utf-8")
    if "json" in opts:
        Path(opts["json"]).write_text(json.dumps({k: v for k, v in s.items()}, indent=1, default=str), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

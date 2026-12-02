"""Run 52 lane E: the before/after table of every Snow and Forest enemy (Run 51 sheets and numbers vs the R52 sheets), AS PLAYED, from the sheets' own holds (no capture needed):
  python tools/r52e/report_table.py [--json=<out>]
Played clips per enemy: idle (idle_r45 when the sheet has it: R45 REAL ATTACKS is ON), walk, and the attack's clip_tell / clip_attack / clip_recover (the R45 data merged, then the R52 overlay).
Ticks a drawing: a clip with holds = those ticks (raw), or its holds stretched over the state's data ticks; a base clip = 60 / fps; a one-shot clip shorter than its state holds its last drawing for the rest.
Reports: longest hold as played, tell drawings, median ticks a drawing (over every played clip's drawings)."""
import importlib.util
import json
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("enemy_step", ROOT / "tools" / "r52" / "enemy_step.py")
es = importlib.util.module_from_spec(spec)
spec.loader.exec_module(es)


def sheets_for(eid: str, world: str, r52: bool):
    nm = eid.split("_", 1)[1]
    ship_j = ROOT / "assets" / "enemies" / world / nm / f"{nm}.json"
    r52_j = es.R52_ART / world / nm / f"{nm}.json"
    use = r52_j if (r52 and r52_j.exists()) else ship_j
    meta = es.jload(use)
    clips: dict[str, dict] = {}
    for n, cd in meta.get("clips", {}).items():
        clips[n] = cd
    for ex in meta.get("extra", []) or []:
        for n, cd in ex.get("clips", {}).items():
            clips[n] = cd  # an extra clip replaces a base clip of the same name
    return clips, use == r52_j


def played_ticks(cd: dict, state_ticks: int | None, one_shot_fill: bool) -> list[int]:
    t = es.clip_ticks(cd, state_ticks)
    if one_shot_fill and state_ticks and not cd.get("loop") and cd.get("loop_from") is None and sum(t) < state_ticks:
        t = list(t)
        t[-1] += state_ticks - sum(t)  # a one-shot clip shorter than its state holds its last drawing
    return t


def analyse(eid: str, world: str, r52: bool) -> dict:
    data = es.jload(next(p for e, w, p in es.ids() if e == eid))
    ship_eff, eff = es.effective(data, eid)
    d = eff if r52 else ship_eff
    clips, is52 = sheets_for(eid, world, r52)
    rows: dict[str, list[int]] = {}
    for base in ("idle", "walk"):
        n = f"{base}_r45" if f"{base}_r45" in clips else base
        if n in clips:
            rows[n] = played_ticks(clips[n], None, False)
    tells = 0
    for aid, a in (d.get("attacks", {}) or {}).items():
        for key, tk in (("clip_tell", "tell_f"), ("clip_attack", "active_f"), ("clip_recover", "recover_f")):
            cn = str(a.get(key) or "")
            if cn in clips:
                st = int(a.get(tk, 0) or 0)
                rows[f"{aid}:{cn}"] = played_ticks(clips[cn], st, True)
                if key == "clip_tell":
                    tells = max(tells, int(clips[cn].get("frames", 0)))
    allt = [v for r in rows.values() for v in r]
    iw = [v for n, r in rows.items() if n.startswith(("idle", "walk")) for v in r]
    return {"r52_sheet": is52, "idle_walk_longest": max(iw) if iw else 0, "longest": max(allt) if allt else 0, "median": statistics.median(allt) if allt else 0, "tell_drawings": tells,
            "idle": next((r for n, r in rows.items() if n.startswith("idle")), []), "rows": {k: v for k, v in rows.items()}}


def main() -> None:
    out = {}
    for eid, world, _ in es.ids():
        out[eid] = {"run51": analyse(eid, world, False), "r52": analyse(eid, world, True)}
    for eid, v in out.items():
        a, b = v["run51"], v["r52"]
        print(f"{eid:22s} idle/walk longest {a['idle_walk_longest']:3d} -> {b['idle_walk_longest']:3d}   longest {a['longest']:3d} -> {b['longest']:3d}   tell drawings {a['tell_drawings']} -> {b['tell_drawings']}   median {a['median']} -> {b['median']}   r52 sheet {b['r52_sheet']}")
    for a in sys.argv[1:]:
        if a.startswith("--json="):
            Path(a[7:]).write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8")


main()

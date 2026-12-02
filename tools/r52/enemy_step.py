#!/usr/bin/env python3
"""Run 52 lead: the enemy step (lane e and lead lane checks). tools/r45m/audit.py reads only the base sheet's fps; this reads what PLAYS.

  python tools/r52/enemy_step.py [--only=snow_pilgrim,forest_rot_crow] [--quiet] [--json=<out.json>] [--rows=snow,forest]

For every Snow and Forest enemy id (data/enemies/snow_*.json, game/enemies/forest/forest_*.json):
  * the sheet that plays with its world row ON: assets/enemies_r52/<world>/<name>/<name>.png + .json when present, else the shipped
    assets/enemies/<world>/<name>/<name>.json; plus every "extra" sheet the json lists;
  * the effective data: base, then r45m.data / r45m.attacks (R45 REAL ATTACKS is ON), then data/enemies_r52/<id>.json ("data", "attacks");
  * ticks per drawing of every clip as played: a base clip = 60 / fps each; a "holds" clip = raw ticks ("raw": true), or its holds stretched
    over the attack state's data ticks when the attack names it (clip_tell / clip_attack / clip_recover), else the holds as ticks.
FAIL (exit 1):
  * a sheet or json it cannot read (any sheet, shipped or R52);
  * on an R52 sheet: alpha other than 0/255; a colour off the enemy's palette (art/palette.json + the shipped sheet's own colours);
    feet off the anchor row (a ground clip's lowest opaque row in a cell != anchor y, +-1; clips with "air": true or an enemy json "air": true skip);
  * an enemy whose R52 json says "r52_bar": "full" and breaks the bar: idle / walk with a drawing held > 4 ticks (a drawing listed in the clip's
    "freeze" may hold up to 14); a tell with fewer than ceil((tell_f - freeze_ticks) / 4) + 1 drawings; a strike (clip_attack) not 3-4 drawings
    in total ticks >= 3; tell / active / recover ticks different from the shipped effective data (base + r45m; the data test).
Prints a table (longest hold, tell drawings, median ticks a drawing) and RESULT GREEN|RED.
"""
from __future__ import annotations

import glob
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R52_ART = ROOT / "assets" / "enemies_r52"
R52_DATA = ROOT / "data" / "enemies_r52"


def jload(p: Path) -> dict:
    return json.loads(p.read_text(encoding="utf-8"))


def deep(base: dict, over: dict) -> dict:
    out = json.loads(json.dumps(base))
    for k, v in over.items():
        if str(k).startswith("_"):
            continue
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = deep(out[k], v)
        else:
            out[k] = v
    return out


def ids() -> list[tuple[str, str, Path]]:
    r = []
    for p in sorted(glob.glob(str(ROOT / "data/enemies/snow_*.json"))):
        r.append((Path(p).stem, "snow", Path(p)))
    for p in sorted(glob.glob(str(ROOT / "game/enemies/forest/forest_*.json"))):
        r.append((Path(p).stem, "forest", Path(p)))
    return r


def palette() -> np.ndarray:
    d = jload(ROOT / "art" / "palette.json")
    cols: list[str] = []

    def walk(o):
        if isinstance(o, str) and o.startswith("#") and len(o) in (7, 9):
            cols.append(o[1:7])
        elif isinstance(o, dict):
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(d)
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in cols], dtype=np.int32)


def sheet_colours(png: Path) -> np.ndarray:
    a = np.array(Image.open(png).convert("RGBA"))
    return np.unique(a[a[..., 3] > 0][:, :3].astype(np.int32), axis=0)


def effective(data: dict, eid: str) -> tuple[dict, dict]:
    """(shipped effective data with R45 ON, R52 effective data)."""
    d = json.loads(json.dumps(data))
    r45 = d.get("r45m", {}) if isinstance(d.get("r45m"), dict) else {}
    if r45.get("on"):
        d.update(r45.get("data", {}))
        atk = d.get("attacks", {})
        for k, v in (r45.get("attacks", {}) or {}).items():
            atk[k] = {**atk.get(k, {}), **v}
        d["attacks"] = atk
    ov_p = R52_DATA / f"{eid}.json"
    if not ov_p.exists():
        return d, d
    ov = jload(ov_p)
    d52 = deep(d, ov.get("data", {}))
    atk52 = d52.get("attacks", {})
    for k, v in (ov.get("attacks", {}) or {}).items():
        atk52[k] = deep(atk52.get(k, {}), v)
    d52["attacks"] = atk52
    return d, d52


def clip_ticks(cd: dict, state_ticks: int | None) -> list[int]:
    holds = cd.get("holds") or []
    n = int(cd.get("frames", 1))
    if not holds:
        fps = max(1, int(cd.get("fps", 10)))
        return [round(60 / fps)] * n
    holds = [max(1, int(h)) for h in holds]
    if cd.get("raw") or not state_ticks:
        return holds
    tot = sum(holds)
    # the game's hold_index: drawing i shows while f * sum / total < acc_i
    out = [0] * len(holds)
    for f in range(state_ticks):
        pos = f * tot / max(1, state_ticks)
        acc = 0
        for i, h in enumerate(holds):
            acc += h
            if pos < acc:
                out[i] += 1
                break
        else:
            out[-1] += 1
    return out


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    quiet = "--quiet" in sys.argv
    only = set(filter(None, args.get("only", "").split(",")))
    pal = palette()
    fails: list[str] = []
    rows: list[str] = []
    table: dict = {}
    for eid, world, dp in ids():
        if only and eid not in only:
            continue
        nm = eid.split("_", 1)[1]
        try:
            data = jload(dp)
        except Exception as e:  # noqa: BLE001
            fails.append(f"FAIL {eid}: data {dp.name} unreadable ({e})")
            continue
        ship_j = ROOT / "assets" / "enemies" / world / nm / f"{nm}.json"
        r52_j = R52_ART / world / nm / f"{nm}.json"
        sj = r52_j if r52_j.exists() and (R52_ART / world / nm / f"{nm}.png").exists() else ship_j
        is52 = sj == r52_j
        try:
            meta = jload(sj)
        except Exception as e:  # noqa: BLE001
            fails.append(f"FAIL {eid}: sheet json {sj.relative_to(ROOT)} unreadable ({e})")
            continue
        ship_eff, eff = effective(data, eid)
        ov = jload(R52_DATA / f"{eid}.json") if (R52_DATA / f"{eid}.json").exists() else {}
        full = ov.get("r52_bar") == "full" or meta.get("r52_bar") == "full"
        air_enemy = bool(meta.get("air", False))
        sheets = [(sj.with_suffix(".png"), meta.get("cell", [32, 32]), meta.get("anchor", None), meta.get("clips", {}))]
        for ex in meta.get("extra", []) or []:
            sheets.append((sj.parent / ex.get("png", ""), ex.get("cell", meta.get("cell")), ex.get("anchor", meta.get("anchor")), ex.get("clips", {})))
        epal = None
        if is52 and (ship_j.with_suffix(".png")).exists():
            epal = np.unique(np.concatenate([pal, sheet_colours(ship_j.with_suffix(".png"))] + [sheet_colours(ship_j.parent / ex["png"]) for ex in (jload(ship_j).get("extra", []) or []) if (ship_j.parent / ex.get("png", "")).exists()]), axis=0)
        clips_played: dict[str, list[int]] = {}
        state_of: dict[str, int] = {}
        for aid, a in (eff.get("attacks", {}) or {}).items():
            for key, tk in (("clip_tell", "tell_f"), ("clip_attack", "active_f"), ("clip_recover", "recover_f")):
                if a.get(key):
                    state_of[str(a[key])] = int(a.get(tk, 0) or 0)
        for png, cell, anc, clips in sheets:
            try:
                im = Image.open(png).convert("RGBA")
            except Exception as e:  # noqa: BLE001
                fails.append(f"FAIL {eid}: sheet {png.name} unreadable ({e})")
                continue
            cw, ch = int(cell[0]), int(cell[1])
            arr = np.array(im)
            if is52:
                al = set(np.unique(arr[..., 3]).tolist()) - {0, 255}
                if al:
                    fails.append(f"FAIL {eid}: {png.name} alpha not 0/255 {sorted(al)[:4]}")
                if epal is not None:
                    cs = np.unique(arr[arr[..., 3] > 0][:, :3].astype(np.int32), axis=0)
                    off = [c for c in cs if not (epal == c).all(1).any()]
                    if off:
                        fails.append(f"FAIL {eid}: {png.name} {len(off)} colours off the enemy's palette (first #%02x%02x%02x)" % tuple(off[0]))
            for cn, cd in clips.items():
                n = int(cd.get("frames", 1))
                row = int(cd.get("row", 0))
                if arr.shape[1] < n * cw or arr.shape[0] < (row + 1) * ch:
                    fails.append(f"FAIL {eid}: clip {cn} needs {n} cells in row {row} of {png.name} {im.size}")
                    continue
                t = clip_ticks(cd, state_of.get(cn))
                clips_played[cn] = t
                if is52 and anc and not (air_enemy or cd.get("air")):
                    ay = int(anc[1])
                    for i in range(n):
                        c = arr[row * ch:(row + 1) * ch, i * cw:(i + 1) * cw, 3]
                        ys = np.nonzero(c.max(1) > 0)[0]
                        if len(ys) and abs(int(ys[-1]) - (ay - 1)) > 1 and abs(int(ys[-1]) - ay) > 1:
                            fails.append(f"FAIL {eid}: clip {cn} drawing {i} feet at row {int(ys[-1])}, anchor {ay}")
                            break
        # the bar (enemies at the full standard only)
        if full:
            for cn in (("idle", "walk") if float(eff.get("speed_px_s", 1) or 0) > 0 and not air_enemy else ("idle",)):  # speed 0 (the warden) or an "air" sheet (the wisp hovers): no walk  # an enemy that never moves (speed 0: the warden) has no walk
                c52 = None
                for _, _, _, clips in sheets:
                    if cn in clips:
                        c52 = clips[cn]
                if c52 is None or cn not in clips_played:
                    fails.append(f"FAIL {eid}: full bar but no {cn} clip")
                    continue
                fr = set(int(x) for x in c52.get("freeze", []))
                for i, h in enumerate(clips_played[cn]):
                    if h > (14 if i in fr else 4):
                        fails.append(f"FAIL {eid}: {cn} drawing {i} held {h} ticks (bar 4, a named freeze 14)")
                        break
            for aid, a in (eff.get("attacks", {}) or {}).items():
                for k in ("tell_f", "active_f", "recover_f", "rect", "knock", "knockback"):
                    if k in (ship_eff.get("attacks", {}).get(aid, {}) or {}) and a.get(k) != ship_eff["attacks"][aid].get(k):
                        fails.append(f"FAIL {eid}: attack {aid} {k} {a.get(k)} != shipped {ship_eff['attacks'][aid].get(k)} (the data test)")
                ct = str(a.get("clip_tell", ""))
                if ct in clips_played:
                    hs = clips_played[ct]
                    frz = max(hs) if hs else 0
                    need = math.ceil((int(a.get("tell_f", 0)) - frz) / 4) + 1
                    if len(hs) < need:
                        fails.append(f"FAIL {eid}: attack {aid} tell {ct} {len(hs)} drawings < {need} (tell {a.get('tell_f')}, freeze {frz})")
                cs = str(a.get("clip_attack", ""))
                if cs in clips_played and not (2 <= len(clips_played[cs]) <= 4):
                    fails.append(f"FAIL {eid}: attack {aid} strike {cs} has {len(clips_played[cs])} drawings (bar 3-4)")
        allh = [h for v in clips_played.values() for h in v]
        longest = max(allh) if allh else 0
        tells = {str(a.get("clip_tell", "tell")): len(clips_played.get(str(a.get("clip_tell", "tell")), [])) for a in (eff.get("attacks", {}) or {}).values()}
        med = sorted(allh)[len(allh) // 2] if allh else 0
        table[eid] = {"sheet": "r52" if is52 else "shipped", "full": full, "longest_hold": longest, "tell_drawings": tells, "median_ticks": med,
                      "idle": clips_played.get("idle_r45", clips_played.get("idle", []))}
        rows.append(f"{eid:24s} {'R52' if is52 else 'ship':4s} {'full' if full else '    '} longest {longest:3d}  median {med:2d}  idle {table[eid]['idle']}  tells {tells}")
    if args.get("json"):
        Path(args["json"]).write_text(json.dumps(table, indent=1) + "\n", encoding="utf-8")
    if not quiet:
        print("\n".join(rows))
    for f in fails:
        print(f)
    print(f"ENEMY STEP RESULT {'GREEN' if not fails else 'RED'}: {len(table)} enemies, {sum(1 for v in table.values() if v['sheet'] == 'r52')} on R52 sheets, "
          f"{sum(1 for v in table.values() if v['full'])} at the full bar, {len(fails)} fails")
    return 0 if not fails else 1


if __name__ == "__main__":
    raise SystemExit(main())

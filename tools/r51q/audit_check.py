"""Run 51 lane Q: the audit's measurable rules on one capture's log (tools/r51q/audit_rec.gd writes <dir>/log.jsonl).
  python tools/r51q/audit_check.py <dir> [<dir> ...] [--json]
Rules (each fault: rule, ticks, how bad):
  floor    a drawn pixel under the footing he stands on or flies over (lowest opaque row > footing + 1), off the wall
  hold     one drawing (clip, frame, texture, region) shown more than 12 of HIS ticks in a row while he is in a fight state (a hit-stop
           freezes his tick: those frames are listed as freeze, the hero's hit feel, not a held drawing)
  pop      the drawn box's centre jumps more than 24 px between two ticks (the lead's POP_BAR is 48: both are listed, [k, rel, abs, ...])
  offtell  a tell / strike tick with his whole body out of the camera view, or a tell mark out of the view
  facing   the body's flip disagrees with his facing off the wall, or a ground tell starts facing away from the hero
  stall    a fight tick where nothing moves (same drawing, same _pos) for more than 30 ticks outside plan / idle
  hidden   a fight tick with no drawing on the body
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HOLD_MAX = 12
REL_POP = 24
POP_BAR = 48
STALL = 30
FIGHT_STATES = {"tell", "strike", "recover", "position", "open", "ridden", "break", "plan"}


def load(d: Path) -> list[dict]:
    rows = []
    for ln in (d / "log.jsonl").read_text(encoding="utf-8").splitlines():
        ln = ln.strip()
        if ln:
            try:
                rows.append(json.loads(ln))
            except json.JSONDecodeError:
                pass
    return rows


def ident(r: dict) -> tuple:
    return (r.get("clip"), r.get("fr"), r.get("tex"), tuple(r.get("reg") or []), r.get("flip"))


def spans(ticks: list[int]) -> list[list[int]]:
    out: list[list[int]] = []
    for t in ticks:
        if out and t == out[-1][1] + 1:
            out[-1][1] = t
        else:
            out.append([t, t])
    return out


def check(rows: list[dict]) -> dict:
    faults: dict[str, list] = {k: [] for k in ("floor", "hold", "pop", "offtell", "facing", "stall", "hidden", "freeze")}
    floor_t: list[int] = []
    worst_sink = 0
    run_start = 0
    for i, r in enumerate(rows):
        bb = r.get("bb") or []
        k = int(r["k"])
        fight = r.get("st") == "fight"
        if bb and not r.get("wall"):
            # standing (his feet on the footing he stands on): that footing; in the air: the den's floor (a jump-through ledge he flies past is not a floor)
            grounded = r.get("sy") is not None and abs(float(r["pos"][1]) - float(r["sy"])) <= 1.0
            ref = r.get("sy") if grounded else r.get("floor")
            low = int(bb[3]) - 1
            if ref is not None and low > int(ref) + 1:
                floor_t.append(k)
                worst_sink = max(worst_sink, low - int(ref))
        if fight and not bb:
            faults["hidden"].append(k)
        if bb and r.get("view"):
            vx, vy = r["view"]
            off = bb[2] < vx or bb[0] > vx + 640 or bb[3] < vy or bb[1] > vy + 360
            mk = r.get("marks") or []
            moff = bool(mk) and (mk[2] < vx or mk[0] > vx + 640 or mk[3] < vy or mk[1] > vy + 360)
            if r.get("br") in ("tell", "strike") and (off or moff):
                faults["offtell"].append([k, r.get("br"), r.get("mv"), "body" if off else "mark"])
        # (the turn clip flips his facing half-way through its own drawings: not a fault)
        if bb and not r.get("wall") and fight and r.get("flip") != (int(r.get("face", 1)) < 0) and r.get("br") not in ("ridden",) and r.get("clip") != "turn":
            faults["facing"].append([k, r.get("br"), r.get("mv"), r.get("clip")])
        if i > 0:
            p = rows[i - 1]
            pb = p.get("bb") or []
            if bb and pb:
                c0 = ((pb[0] + pb[2]) / 2.0, (pb[1] + pb[3]) / 2.0)
                c1 = ((bb[0] + bb[2]) / 2.0, (bb[1] + bb[3]) / 2.0)
                d_abs = max(abs(c1[0] - c0[0]), abs(c1[1] - c0[1]))
                pp, pq = p.get("pos"), r.get("pos")
                rel = max(abs((c1[0] - pq[0]) - (c0[0] - pp[0])), abs((c1[1] - pq[1]) - (c0[1] - pp[1])))
                # a pop is what the eye sees: the drawn box's centre jumping (his _pos may snap while the drawing stays: not a pop)
                if d_abs > REL_POP:
                    faults["pop"].append([k, round(rel), round(d_abs), f"{p.get('clip')}:{p.get('fr')}->{r.get('clip')}:{r.get('fr')}", p.get("br"), r.get("br"), r.get("mv")])
            if ident(r) != ident(p):
                q = rows[run_start]
                # counted in HIS ticks (bt): a hit-stop freezes his tick and his drawing with it (the hero's hit feel, its own list below), not a held drawing
                n = (int(p["bt"]) - int(q["bt"]) + 1) if ("bt" in p and "bt" in q) else k - int(q["k"])
                if n > HOLD_MAX and q.get("st") == "fight":
                    faults["hold"].append([int(q["k"]), n, f"{q.get('clip')}:{q.get('fr')}", q.get("br"), q.get("mv")])
                run_start = i
    if rows:
        q = rows[run_start]
        n = (int(rows[-1]["bt"]) - int(q["bt"]) + 1) if ("bt" in rows[-1] and "bt" in q) else int(rows[-1]["k"]) - int(q["k"]) + 1
        if n > HOLD_MAX and q.get("st") == "fight":
            faults["hold"].append([int(q["k"]), n, f"{q.get('clip')}:{q.get('fr')}", q.get("br"), q.get("mv"), "to the end"])
    # stall: same drawing and the same _pos for > STALL ticks in an acting brain state
    s0 = 0
    for i in range(1, len(rows) + 1):
        same = i < len(rows) and ident(rows[i]) == ident(rows[s0]) and rows[i].get("pos") == rows[s0].get("pos")
        if not same:
            n = (int(rows[i - 1]["bt"]) - int(rows[s0]["bt"]) + 1) if ("bt" in rows[s0]) else i - s0
            q = rows[s0]
            if n > STALL and q.get("st") == "fight" and q.get("br") not in ("plan", "idle"):
                faults["stall"].append([int(q["k"]), n, q.get("br"), q.get("mv"), f"{q.get('clip')}:{q.get('fr')}"])
            s0 = i
    # freeze (not a fault: the hero's hit-stop): his tick (bt) not advancing for > HOLD_MAX frames in a row
    f0 = 0
    for i in range(1, len(rows) + 1):
        if i < len(rows) and "bt" in rows[i] and rows[i]["bt"] == rows[i - 1]["bt"]:
            continue
        if i - f0 > HOLD_MAX and rows[f0].get("st") == "fight":
            faults["freeze"].append([int(rows[f0]["k"]), i - f0, rows[f0].get("br"), rows[f0].get("mv"), f"{rows[f0].get('clip')}:{rows[f0].get('fr')}"])
        f0 = i
    # a ground tell that starts facing away from the hero
    for i, r in enumerate(rows):
        if i > 0 and r.get("br") == "tell" and rows[i - 1].get("br") != "tell" and not r.get("wall") and r.get("hero"):
            dx = r["hero"][0] - r["pos"][0]
            if abs(dx) > 24 and (dx > 0) != (int(r.get("face", 1)) > 0):
                faults["facing"].append([int(r["k"]), "tell start faces away", r.get("mv"), round(dx)])
    out = {"ticks": len(rows), "floor": {"ticks": len(floor_t), "spans": spans(floor_t)[:12], "worst_px": worst_sink}}
    for k in ("hold", "pop", "offtell", "facing", "stall"):
        out[k] = faults[k][:40]
        out[k + "_n"] = len(faults[k])
    out["freeze"] = faults["freeze"][:40]
    out["freeze_n"] = len(faults["freeze"])
    out["hidden_n"] = len(faults["hidden"])
    out["hidden"] = spans(faults["hidden"])[:12]
    seq: list[str] = []
    for r in rows:
        tag = f"{r.get('st')}/{r.get('br')}/{r.get('mv')}"
        if not seq or seq[-1].split("@")[0] != tag:
            seq.append(f"{tag}@{r['k']}")
    out["states"] = seq[:60]
    return out


def main() -> int:
    dirs = [Path(a) for a in sys.argv[1:] if not a.startswith("--")]
    as_json = "--json" in sys.argv
    allr = {}
    for d in dirs:
        rows = load(d)
        res = check(rows)
        allr[d.name] = res
        (d / "check.json").write_text(json.dumps(res, indent=1), encoding="utf-8", newline="\n")
        if as_json:
            continue
        print(f"== {d.name}: {res['ticks']} ticks | floor {res['floor']['ticks']} (worst {res['floor']['worst_px']} px) {res['floor']['spans'][:4]} | hold {res['hold_n']} | pop {res['pop_n']} | offtell {res['offtell_n']} | facing {res['facing_n']} | stall {res['stall_n']} | hidden {res['hidden_n']}")
        print("   states:", " ".join(res["states"][:24]))
        for k in ("hold", "pop", "offtell", "facing", "stall"):
            for f in res[k][:6]:
                print(f"   {k}: {f}")
    if as_json:
        print(json.dumps(allr, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())

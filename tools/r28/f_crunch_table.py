"""Run 28 lane F: the crunch hit log as a table (CRUNCH.md), from tools/r28/f_crunch_probe.gd's log.json files.

    python tools/r28/f_crunch_table.py proofs/r28/f/crunch_after
"""
import json
import sys
from pathlib import Path


def row(d: Path) -> str:
    log = json.loads((d / "log.json").read_text())
    if not log["hits"]:
        return f"| {d.name} | no hit landed | | | | | | | |"
    rows = [r for r in log["rows"] if r["rel"] != -999]
    pre = [r for r in log["rows"] if r["rel"] == -999]
    h = log["hits"][-1]
    rf0 = rows[0]["hero_rf"]
    hold = 0
    for r in rows:
        if r["hero_rf"] == rf0 and r["hero_state"] == rows[0]["hero_state"]:
            hold += 1
        else:
            break
    tf = 0
    for r in rows:
        if r["target_hs"] > 0:
            tf += 1
        else:
            break
    full = sum(1 for r in rows[:14] if "rim_only=false" in r["flash"])
    rim = sum(1 for r in rows[:14] if "rim_only=true" in r["flash"])
    vy = [r["visual_pos"][1] - r["target_pos"][1] for r in rows[:3]]
    tx0 = rows[0]["target_pos"][0]
    txs = [r["target_pos"][0] for r in rows]
    first_move = next((r["rel"] for r in rows if r["target_pos"][0] != tx0), None)
    shk = max(r["shake"][0] for r in rows)
    fx_new = [n for n in rows[0]["fx"] if n not in (pre[-1]["fx"] if pre else []) and not n.startswith("@")]
    snd = [s for s in log["sounds"][-4:]]
    return (f"| {d.name} | {h['move']} | {h['hero_hs']} (held {hold}) | {h['target_hs']} (seen {tf}) | {full} + {rim} | "
            f"visual dy {vy} | {shk} px | {', '.join(fx_new)} | {', '.join(snd)} | {max(abs(x - tx0) for x in txs)} px from t+{first_move} |")


def main(root: Path) -> None:
    print("| Hit | Move | Hero frozen | Target frozen | Flash full + rim | Squash | Shake | New fx at contact | Sounds | Knockback |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for t in ["light", "finisher", "heavy", "kill", "boss", "bossbig", "run", "air", "run_moving", "air_moving"]:
        if (root / t / "log.json").exists():
            print(row(root / t))


if __name__ == "__main__":
    main(Path(sys.argv[1]))

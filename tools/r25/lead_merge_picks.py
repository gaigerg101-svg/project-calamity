"""Run 25 (the lead): merge the lanes' pick rows (docs/goal25/picks_<lane>.json, a list of rows or {"picks": [...]}) into data/fx_picks.json.
A row is keyed by its "row" field: a lane's row replaces the same key, a new key is appended. Prints what changed. Run at each build:
  python tools/r25/lead_merge_picks.py [--dry]
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    dry = "--dry" in sys.argv
    main_p = ROOT / "data" / "fx_picks.json"
    d = json.loads(main_p.read_text(encoding="utf-8"))
    picks = d["picks"]
    at = {str(r.get("row")): i for i, r in enumerate(picks)}
    changed = []
    for lane in ("l", "c", "a"):
        p = ROOT / "docs" / "goal25" / f"picks_{lane}.json"
        if not p.exists():
            continue
        rows = json.loads(p.read_text(encoding="utf-8"))
        if isinstance(rows, dict):
            rows = rows.get("picks", rows.get("rows", []))
        for r in rows:
            if "row" not in r and "id" in r:  # lane A writes "id": map it to the main file's row form
                r = {"row": r["id"], "event": r.get("what", ""), "cell": r.get("picked", ""), "effect": r.get("what", ""), "who": "Fable (GG to confirm)", "why": r.get("why", ""), "from": r.get("from", []), "sheet": r.get("sheet", "")}
            k = str(r.get("row"))
            if k in at:
                if picks[at[k]] != r:
                    picks[at[k]] = r
                    changed.append(f"{lane}: replaced {k}")
            else:
                at[k] = len(picks)
                picks.append(r)
                changed.append(f"{lane}: added {k}")
    print("\n".join(changed) or "no pick rows changed")
    if changed and not dry:
        main_p.write_text(json.dumps(d, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

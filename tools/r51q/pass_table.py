"""Run 51 lane Q: the audit's pass table: every capture of one tag beside the same capture of another (e.g. pass 2 `all` = every R51 row ON vs pass 1 `on`
= Run 50 as shipped), one markdown row each: floor ticks (worst px), holds > 12 ticks in a fight state, pops > 24 / > 48 px (the worst with its pair),
tell marks off the view, facing, stalls.
  python tools/r51q/pass_table.py --new=all --old=on [--dir=C:/Users/gaige/calamity-captures/r51q] [--md=<out.md>]"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from audit_check import check, load  # noqa: E402

BASE = Path("C:/Users/gaige/calamity-captures/r51q")


def cell(r: dict | None) -> tuple[str, dict]:
    if r is None:
        return "-", {}
    pops = r["pop"]
    p48 = [p for p in pops if p[2] > 48]
    worst = max(pops, key=lambda p: p[2]) if pops else None
    holds = ", ".join(f"{h[2]} {h[1]}t ({h[3]})" for h in r["hold"][:3])
    s = (f"floor {r['floor']['ticks']}t/{r['floor']['worst_px']}px; hold {r['hold_n']}{(': ' + holds) if holds else ''}; "
         f"pop {r['pop_n']} (>48: {len(p48)}){(' worst ' + str(worst[2]) + ' ' + worst[3]) if worst else ''}; offtell {r['offtell_n']}; facing {r['facing_n']}; stall {r['stall_n']}")
    return s, {"floor": r["floor"]["ticks"], "hold": r["hold_n"], "p48": len(p48), "off": r["offtell_n"], "face": r["facing_n"], "stall": r["stall_n"]}


def main() -> int:
    opt = {a.split("=", 1)[0][2:]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    base = Path(opt.get("dir", str(BASE)))
    new, old = opt.get("new", "all"), opt.get("old", "on")
    names = sorted({d.name[: -len(new) - 1] for d in base.glob(f"*_{new}") if (d / "log.jsonl").exists()})
    lines = [f"| capture | {old} (before) | {new} (now) | verdict |", "|---|---|---|---|"]
    for n in names:
        rn = check(load(base / f"{n}_{new}"))
        od = base / f"{n}_{old}"
        ro = check(load(od)) if (od / "log.jsonl").exists() else None
        so, ko = cell(ro)
        sn, kn = cell(rn)
        worse = [k for k in kn if ko and kn[k] > ko.get(k, 0)]
        better = [k for k in kn if ko and kn[k] < ko.get(k, 0)]
        verdict = ("worse: " + ",".join(worse) if worse else "") + (" better: " + ",".join(better) if better else "")
        lines.append(f"| {n} | {so} | {sn} | {verdict.strip() or 'same'} |")
    out = "\n".join(lines)
    print(out)
    if "md" in opt:
        Path(opt["md"]).write_text(out + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())

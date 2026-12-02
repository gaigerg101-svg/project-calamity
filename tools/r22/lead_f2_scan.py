#!/usr/bin/env python3
"""Run 22 lead: scan every F2 add_toggle / add_number / add_info in game/ rooms/ (static), resolve the tab, print counts per tab.
  python tools/r22/lead_f2_scan.py [--tab=LIGHT] [--json=out.json] [--gg=<f2_tunables.cfg>: flag toggles GG saved off their default]
"""
from __future__ import annotations
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CALL = re.compile(r"F2Tunables\.add_(toggle|number|info)\(\s*([^,]+?)\s*,\s*([^,]+?)\s*,\s*\"([^\"]*)\"", re.S)
CONSTS: dict[str, str] = {}

def consts() -> None:
    for p in list((ROOT / "game").rglob("*.gd")) + list((ROOT / "rooms").rglob("*.gd")):
        t = p.read_text(encoding="utf-8", errors="replace")
        cn = re.search(r"^class_name\s+(\w+)", t, re.M)
        for m in re.finditer(r"^const\s+(\w+)\s*(?::\s*\w+)?\s*=\s*(&?\"[^\"]*\")", t, re.M):
            v = m.group(2).lstrip("&").strip('"')
            CONSTS[m.group(1) + "@" + str(p)] = v
            if cn:
                CONSTS[cn.group(1) + "." + m.group(1)] = v

def resolve(expr: str, path: Path) -> str:
    e = expr.strip()
    if e.startswith('"') or e.startswith('&"'):
        return e.lstrip("&").strip('"')
    return CONSTS.get(e + "@" + str(path)) or CONSTS.get(e) or "?" + e

def scan() -> list[dict]:
    consts()
    rows = []
    for p in sorted(list((ROOT / "game").rglob("*.gd")) + list((ROOT / "rooms").rglob("*.gd"))):
        t = p.read_text(encoding="utf-8", errors="replace")
        for m in CALL.finditer(t):
            line = t.count("\n", 0, m.start()) + 1
            # default: for toggles, the arg after the description
            rest = t[m.end(): m.end() + 900]
            dflt = ""
            if m.group(1) == "toggle":
                dm = re.match(r'\s*,\s*"[^"]*"\s*,\s*([^,\n]+?)\s*[,)]\s*(?:#.*)?$', rest.split("\n")[0] + ")" if False else rest)
                if dm is None:
                    dm = re.match(r'\s*,\s*"[^"]*"\s*,\s*([^,\n]+?)\s*[,)]', rest)
                dflt = dm.group(1).strip() if dm else "?"
            rows.append({"kind": m.group(1), "tab": resolve(m.group(2), p), "id": resolve(m.group(3), p), "label": m.group(4),
                         "file": str(p.relative_to(ROOT)).replace("\\", "/"), "line": line, "default": dflt})
    return rows

def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    rows = scan()
    gg = {}
    if "gg" in args:
        for ln in Path(args["gg"]).read_text(encoding="utf-8").splitlines():
            if "=" in ln and not ln.startswith("["):
                k, v = ln.split("=", 1); gg[k.strip()] = v.strip()
    if "tab" in args:
        for r in rows:
            if r["tab"] == args["tab"]:
                g = gg.get(r["id"], "")
                print(f'{r["kind"][:3]} {r["id"]:<32} dflt={r["default"]:<10} gg={g:<6} {r["file"]}:{r["line"]}  {r["label"]}')
    else:
        per: dict[str, list[int]] = {}
        for r in rows:
            c = per.setdefault(r["tab"], [0, 0, 0]); c[["toggle", "number", "info"].index(r["kind"])] += 1
        tot = [0, 0, 0]
        for k in sorted(per):
            print(f"{k:<14} toggles {per[k][0]:>3}  numbers {per[k][1]:>3}  info {per[k][2]:>3}")
            tot = [a + b for a, b in zip(tot, per[k])]
        print(f"TOTAL          toggles {tot[0]:>3}  numbers {tot[1]:>3}  info {tot[2]:>3}  rows {sum(tot)}")
    if "json" in args:
        Path(args["json"]).write_text(json.dumps(rows, indent=1), encoding="utf-8")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

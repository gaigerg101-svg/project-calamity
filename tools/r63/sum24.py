"""Run 63 lead (from tools/r62/sum24.py): Run 62 lead (from tools/r61/sum24.py; the stage stays tools/r57/boss_balance.tscn, FROZEN, and prints "R57 BOSSES"): add up a 24-fight reading (four seed logs). Usage: lead_sum24.py <log> <log> <log> <log>"""
import json, re, sys
tot = {"wins": 0, "fights": 0}
hits, deaths, lands_l, lands_u = {}, {}, {}, {}
ttk, phases, notell, nomark, noname, errs, extra = [], [], 0, 0, 0, 0, set()
for p in sys.argv[1:]:
    t = open(p, encoding="utf-8", errors="replace").read()
    errs += t.count("SCRIPT ERROR")
    m = re.search(r"R57 BOSSES (.*)", t)
    if not m:
        print("NO SUMMARY in", p); continue
    line = m.group(1)
    w = re.search(r"wins=(\d+)/(\d+)", line)
    tot["wins"] += int(w.group(1)); tot["fights"] += int(w.group(2))
    tk = float(re.search(r"ttk_median_s=(-?[\d.]+)", line).group(1))  # -1.0 = the seed won no fight (Run 58: the wreck row ON, seed 13)
    ph = json.loads(re.search(r"phase_share=(\[[^\]]*\])", line).group(1))
    if tk >= 0.0:
        ttk.append(tk); phases.append(ph)
    else:
        ttk_none = True
    for key, dst in (("hits_by_move", hits), ("deaths_by_move", deaths)):
        mm = re.search(key + r"=(\{[^}]*\})", line)
        for k, v in (json.loads(mm.group(1)) if mm else {}).items():
            dst[k] = dst.get(k, 0) + int(v)
    notell += int(re.search(r"deaths_with_no_named_tell=(\d+)", line).group(1))
    mm = re.search(r"hits_with_no_live_mark=(\d+)", line); nomark += int(mm.group(1)) if mm else 0
    mm = re.search(r"hits_with_no_named_tell=(\d+)", line); noname += int(mm.group(1)) if mm else 0
    mm = re.search(r"lands_per_move=(\{.*?\}) reader_confusions", line)
    if mm:
        for k, v in json.loads(mm.group(1)).items():
            if isinstance(v, dict):
                lands_l[k] = lands_l.get(k, 0) + int(v.get("lands", v.get("hits", 0))); lands_u[k] = lands_u.get(k, 0) + int(v.get("uses", 0))
            elif isinstance(v, (list, tuple)) and len(v) >= 2:
                lands_l[k] = lands_l.get(k, 0) + int(v[0]); lands_u[k] = lands_u.get(k, 0) + int(v[1])
            elif isinstance(v, str) and "/" in v:  # the stage prints "lands/uses"
                a, b = v.split("/", 1)
                lands_l[k] = lands_l.get(k, 0) + int(a); lands_u[k] = lands_u.get(k, 0) + int(b)
    mm = re.search(r"extra_on=(\S+?)\]", line)
    if mm: extra.add(mm.group(1))
    print(f"  {p[-22:]}: wins {w.group(1)}/{w.group(2)} ttk {tk} phases {ph}")
n = sum(hits.values())
big = max(hits.items(), key=lambda kv: kv[1]) if hits else ("-", 0)
print(f"TOTAL wins {tot['wins']} of {tot['fights']} | ttk medians {min(ttk)}-{max(ttk)} s | min phase share {min(min(p) for p in phases)} | hits {n}, largest {big[0]} {big[1]} = {100.0 * big[1] / max(n, 1):.0f} % | deaths {deaths} | deaths with no tell {notell} | hits with no named tell {noname} | hits with no live mark {nomark} | SCRIPT ERROR {errs} | extra rows {sorted(extra)}")
print("  hits by move", dict(sorted(hits.items(), key=lambda kv: -kv[1])))
if lands_u:
    print("  lands/uses", {k: f"{lands_l.get(k, 0)}/{u} ({100.0 * lands_l.get(k, 0) / max(u, 1):.0f} %)" for k, u in sorted(lands_u.items())})

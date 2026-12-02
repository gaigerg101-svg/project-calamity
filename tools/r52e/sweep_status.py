"""Run 52 lane E: which suites of the sweep list have a PASS, a FAIL (and no later PASS), or nothing yet.  python tools/r52e/sweep_status.py"""
import re

s = open("proofs/r52/e/sweep_h12.txt", errors="ignore").read().replace("\r", "")
ok = set(re.findall(r"suite (\w+): PASS", s))
names = [ln.strip() for ln in open("proofs/r52/e/sweep_suites.txt") if ln.strip()]
fail = [n for n in names if n not in ok and re.search(r"suite %s: FAIL" % n, s)]
none = [n for n in names if n not in ok and n not in fail]
print(len(ok), "PASS of", len(names), "| FAIL:", fail, "| not run / lost:", none[:60])

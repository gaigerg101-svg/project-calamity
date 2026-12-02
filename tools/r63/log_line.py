"""Run 63 lead (from tools/r62/log_line.py): Run 62 lead (from tools/r61/log_line.py): put one progress line on top of the run's lines (after the newest line) and one ITER_LEAD entry. Usage: lead_prog.py <file with: line 1 = progress text; rest = the ITER entry body>"""
import re, sys, time
from pathlib import Path
now = time.strftime("%H:%M")
root = Path("C:/Users/gaige/calamity-demo-3")
txt = Path(sys.argv[1]).read_text(encoding="utf-8").split("\n", 1)
prog, entry = txt[0].strip(), (txt[1].strip("\n") if len(txt) > 1 else "")
p = root / "progress.md"
s = p.read_text(encoding="utf-8")
m = re.search(r"^- \d\d:\d\d ", s, re.M)  # the newest line of the run is the first "- HH:MM " line
assert m, "no progress line found"
s = s[:m.start()] + "- %s %s\n\n" % (now, prog) + s[m.start():]
p.write_text(s, encoding="utf-8", newline="\n")
if entry:
    q = root / "docs/goal63/ITER_LEAD.md"
    t = q.read_text(encoding="utf-8")
    old = "## Overrides of the brief"
    assert t.count(old) == 1
    n = max(int(x) for x in re.findall(r"^(\d+)\. ", t, re.M)) + 1
    t = t.replace(old, "%d. %s %s\n\n" % (n, now, entry) + old)
    q.write_text(t, encoding="utf-8", newline="\n")
print("logged", now)

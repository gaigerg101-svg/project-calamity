"""Run 64 TR: the key events of a take's log (frame in the take: event). python trailer/build/ev.py <take stem> [more...]"""
import sys
from pathlib import Path
KEYS = ("boss_move", "boss_intro", "parry", "boss_phase", "hero_hurt", "hero_died", "boss_end", "granted", "scene", "boss_found", "boss_hp_set", "key", "ctx")
for stem in sys.argv[1:]:
    p = Path("C:/Users/gaige/calamity-demo-3-r62r/captures") / (stem + ".log")
    raw = p.read_bytes()
    t = raw.decode("utf-16") if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else raw.decode("utf-8", "replace")
    st, out = 0, []
    for l in t.splitlines():
        if l.startswith("RECORD_START "):
            st = int(l.split()[1])
        elif l.startswith("R62R ") and l.split()[1].isdigit():
            f = int(l.split()[1]) - st
            e = l.split(" ", 2)[2]
            if e.startswith(KEYS):
                out.append("%d:%s" % (f, e[:38]))
    print("== %s\n%s" % (stem, " | ".join(out)[:1500]))

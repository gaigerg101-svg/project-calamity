p = "tools/r49r/tracks49.py"
s = open(p, encoding="utf-8").read()
a = '"head_p": Track([(0, 0), (2, -8, "s"), (5, -12), (6, 16, "o"), (9, 18), (14, 12, "s"), (22, 0, "s"), (30, 0)]),'
assert s.count(a) == 1
s = s.replace(a, '"head_p": Track([(0, 0), (2, -10, "s"), (3, -13), (5, -16), (6, 16, "o"), (9, 18), (14, 12, "s"), (22, 0, "s"), (30, 0)]),  # round 2: the head LIFTS 6-8 px (nose up ~15 deg) before the thrust')
a = '"jaw": Track([(0, 0), (4, 8), (6, 30, "o"), (9, 34), (14, 24, "s"), (20, 6, "s"), (26, 0)]),'
assert s.count(a) == 1
s = s.replace(a, '"jaw": Track([(0, 0), (2, 10, "s"), (3, 18), (4, 24), (5, 26), (6, 34, "o"), (9, 36), (14, 24, "s"), (20, 6, "s"), (26, 0)]),  # the jaw opens WIDE in the tell (20-26 deg), 34-36 on the thrust')
open(p, "w", encoding="utf-8").write(s)

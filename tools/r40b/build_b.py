"""Run 40 lane B: build ONLY lane B's Snow pieces (ridge = S4 + S5, mountain = S6, join = the Rib Gate) from rooms/snow/_build/build_snow.py, shaped (R38 tag) like Run 38/39 did.
The untagged Run 37 files (the OFF side of R38 SNOW WHOLE) are never rewritten here.
  python tools/r40b/build_b.py <worktree> [ridge|mountain|join ...]
"""
import os
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
sys.path.insert(0, os.path.join(ROOT, 'rooms', 'snow', '_build'))
import build_snow as bs  # noqa: E402
from snowlib import write  # noqa: E402
from snowshape import shape_piece  # noqa: E402

names = sys.argv[2:] or ['ridge', 'mountain', 'join']
for name in names:
    assert name in ('ridge', 'mountain', 'join'), ('lane B builds only its own pieces', name)
    bs.R38 = True
    try:
        pc = shape_piece(getattr(bs, name)())
        print(pc.pid, write(pc, ROOT, '_r38'), 'chunks (r38)')
    finally:
        bs.R38 = False

"""Run 40 lane A: build ONLY lane A's pieces (trail = S1+S2, falls = S3) from rooms/snow/_build/build_snow.py, Run 37's files and the shaped (_r38) ones, exactly as its
__main__ does for every piece (B builds ridge/mountain/join with tools/r40b/build_b.py).
  python tools/r40a/build_a.py [trail] [falls]
"""
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'rooms', 'snow', '_build'))
import build_snow  # noqa: E402
from snowlib import write  # noqa: E402
from snowshape import shape_piece  # noqa: E402


def main() -> int:
    want = sys.argv[1:] or ['trail', 'falls']
    for name in want:
        fn = getattr(build_snow, name)
        build_snow.R38 = False
        pc = fn()
        print(pc.pid, write(pc, ROOT), 'chunks')
        build_snow.R38 = True
        pc2 = shape_piece(fn())
        print(pc2.pid, write(pc2, ROOT, '_r38'), 'chunks (r38)', 'w', pc2.w, 'top', pc2.top, 'route', len(pc2.route))
        build_snow.R38 = False
    return 0


if __name__ == '__main__':
    sys.exit(main())

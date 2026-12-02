"""Run 30 lead: the new checks, each seen red once (python tools/r30/test_checks30.py; exit 0 = all as expected).
- contrast: red on GG's Run 29 Forest (05) and home (12) screenshots, green on his town (10) and the style bible's mountain still.
- floating: red on a prop 10 px above its collider and on one with nothing under it; green on one standing on it.
- invisible: red on a collider top drawn over a flat colour; green on one over a drawn edge.
- floating on Run 29's real Forest capture: reported only (its props touch the collider; see the comment)."""
import json
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import checks30 as c  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
ok = True


def expect(name: str, cond: bool) -> None:
    global ok
    print(("PASS " if cond else "FAIL ") + name)
    ok = ok and cond


bm = c.bible_max()
for f, want in [("05_forest_props_float.png", "FAIL"), ("12_home_spawn_gap.png", "FAIL"), ("10_town_seren_blocks.png", "PASS")]:
    r = c.Res()
    c.contrast(ROOT / "docs/art_ref/gg_playtest_r29" / f, r, bm)
    expect(f"contrast {f} -> {want}", r.rows[0]["level"] == want)
r = c.Res()
c.contrast(ROOT / "docs/style_bible/04_mountain_still.png", r, bm)
expect("contrast bible mountain -> PASS", r.rows[0]["level"] == "PASS")

with tempfile.TemporaryDirectory() as td:
    d = Path(td)
    img = np.full((360, 640, 3), 90, np.uint8)
    img[300:, 320:] = 30  # a drawn floor on the right half only
    Image.fromarray(img).save(d / "f.png")
    frames = {"frames": [{"file": "f.png", "cam_left": 0, "cam_top": 0, "sprites": [
        {"kind": "prop", "name": "floater", "rect": [100, 260, 140, 290]},
        {"kind": "prop", "name": "stander", "rect": [400, 270, 440, 300]},
        {"kind": "prop", "name": "nowhere", "rect": [590, 200, 630, 230]}]}]}
    cols = {"colliders": [{"name": "floor", "pts": [[0, 300], [560, 300], [560, 360], [0, 360]], "one_way": False}]}
    (d / "frames.json").write_text(json.dumps(frames))
    (d / "colliders.json").write_text(json.dumps(cols))
    r = c.Res()
    c.floating(d, r)
    lv = {x["what"].split("/")[-1]: x["level"] for x in r.rows}
    expect("floating floater -> FAIL", lv.get("floater") == "FAIL")
    expect("floating stander -> PASS", lv.get("stander") == "PASS")
    expect("floating nowhere -> FAIL", lv.get("nowhere") == "FAIL")
    r = c.Res()
    c.invisible(d, r)
    expect("invisible: the left half's floor is undrawn -> FAIL", any(x["level"] == "FAIL" for x in r.rows))
    cols["colliders"][0]["pts"] = [[330, 300], [640, 300], [640, 360], [330, 360]]
    (d / "colliders.json").write_text(json.dumps(cols))
    r = c.Res()
    c.invisible(d, r)
    expect("invisible: a drawn floor -> no FAIL", not any(x["level"] == "FAIL" for x in r.rows))

real = ROOT / "proofs/r30/lead/col_forest_r29"
if (real / "colliders.json").exists():
    r = c.Res()
    c.floating(real, r)
    # Not a red: Run 29's Forest props DO touch the floor collider (0 px); GG's "floating" there was the walk band sitting ~20 px under
    # the painting's ground (a look problem the contrast check and the overlay show). Reported, not asserted.
    print(f"INFO floating on Run 29's Forest: {r.fails()} FAIL of {len(r.rows)}")
print("R30 CHECKS TEST", "GREEN" if ok else "RED")
sys.exit(0 if ok else 1)

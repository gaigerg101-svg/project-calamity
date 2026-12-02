"""Run 38 W: the Falls' wall band with soft curtain edges (the lead: the frozen curtain ended in a hard horizontal cut). Writes art/arenas/snow/falls/mid_r38.png + layers_r38.json (Run 37's untouched).
  python tools/r38w/falls_r38.py"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
import falls_bands as FB  # noqa: E402
from snowkit import Strip  # noqa: E402

FB.FEATHER = 120
FB.WOBBLE = 16
fm = FB.SC["mid"]
mw, mh = FB.dims(fm)
mid = FB.wall(mw, mh, fm)
st = Strip(*mid.size)
st.im = mid
st.save(FB.DIR / "mid_r38.png")
d = json.loads((FB.DIR / "layers.json").read_text(encoding="utf-8"))
for ly in d["layers"]:
    if ly["id"] == "mid":
        ly["path"] = "res://art/arenas/snow/falls/mid_r38.png"
d["_about"] = "Run 38 W: Run 37's falls bands with the soft-edged wall (tools/r38w/falls_r38.py)."
(FB.DIR / "layers_r38.json").write_text(json.dumps(d, indent=1), encoding="utf-8")
print("falls mid_r38", mid.size)

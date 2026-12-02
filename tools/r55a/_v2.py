"""scratch: bake the Trooper v2 lunge, a 3x contact sheet + still-part."""
import sys
sys.path.insert(0, "C:/Users/gaige/calamity-demo-3-r55a/tools/r55a")
import trooper55 as t
import trooper_v2 as v
import still55
import clipkit as ck
from PIL import Image

t.ensure_src()
ck.use_source_colours(t.SRC)
P = v.parts()
a = t.bake_clip(v.TELL, P, "v2_tell")
b = t.bake_clip(v.STRIKE, P, "v2_strike")
c = t.bake_clip(v.RECOVER, P, "v2_rec")
idle = Image.open(t.SRC).convert("RGBA")
clips = {"idle": [idle], "lunge_tell_r55": a[0], "lunge_attack_r55": b[0], "lunge_recover_r55": c[0]}
ck.contact_sheet(clips, t.PROOF / "trooper_v2_3x.png", None, scale=3, holds={"lunge_tell_r55": t.TELL_H, "lunge_attack_r55": t.STRIKE_H, "lunge_recover_r55": t.RECOVER_H})
print(still55.still(a[0] + b[0] + c[0], a[1] + b[1] + c[1], a[2] + b[2] + c[2], [p["name"] for p in P]))
im = Image.open(t.PROOF / "trooper_v2_3x.png")
im.crop((0, 0, min(im.width, 1900), im.height)).save("C:/Users/gaige/calamity-demo-3-r55a/proofs/r55/a/work/tmp_view.png")

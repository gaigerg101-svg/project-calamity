"""Print a clip's keypoints compactly (3 decimals) for animate_with_skeleton_v3. python tools/r27/s_kp_print.py <clip.json> [--first]"""
import json, sys
d = json.load(open(sys.argv[1]))
kp = d["keypoints"] if "--first" not in sys.argv else d["keypoints"]
r = lambda k: {"label": k["label"], "x": round(k["x"], 3), "y": round(k["y"], 3), "z_index": k.get("z_index", 0)}
if "--base" in sys.argv:
    print(json.dumps([r(k) for k in d["keypoints"]], separators=(",", ":")))
else:
    print(json.dumps([[r(k) for k in f] for f in kp], separators=(",", ":")))

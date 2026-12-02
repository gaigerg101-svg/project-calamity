"""Lane L (Run 43): write + bake the vent steam candidates (A boil / B twist / C wisps) as assets/fx/r43/v<X>_<piece>/ and their recipes in tools/r43l/recipes/.
usage: python tools/r43l/gen_vent_recipes.py [A B C] [--final: bake the one named candidate as the shipped vent_* strips]   (cool ash palette, no outline, ordered-dither rim, the top fades inside the frame, the grate cropped off: the game draws the grate)"""
import json, os, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ASH = ["#767f9e", "#8f8aa0", "#b5b4d0"]  # no dark tier: the darkest cloud shade is #767f9e (never an outline)
# candidate: (clip, crop rows, loop frames, tell clip/frames)
CANDS = {
    "A": {"clip": "st_a", "keep": [0, 0, 64, 55], "frames": list(range(16)), "blend": 4},
    "B": {"clip": "st_b", "keep": [0, 0, 64, 52], "frames": list(range(16)), "blend": 4},
    "C": {"clip": "st_c", "keep": [0, 0, 64, 52], "frames": list(range(0, 13)), "blend": 4},
}
TELL = {"clip": "st_c", "keep": [0, 0, 64, 52], "frames": [12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]}


def bake(name, rc):
    rc = dict(rc)
    if FINAL:  # the picked candidate bakes into the shipped names: vent_tell / vent_burst / vent_loop / vent_loop2 / vent_loop3 / vent_end
        name = "vent_" + name.split("_", 1)[1]
    rc["kind"] = name
    rc["mode"] = "snap"
    rc["palette"] = ASH
    rc["anchor"] = "bottom-center"
    rc.setdefault("fps", 12)
    rc["keep_rect"] = rc.pop("keep")
    path = os.path.join(ROOT, "tools", "r43l", "recipes", name + ".json")
    json.dump(rc, open(path, "w"), separators=(",", ":"))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "r43l", "bake.py"), path, "--sheet"], check=True)


FINAL = "--final" in sys.argv
for c in ([a for a in sys.argv[1:] if not a.startswith("--")] or list(CANDS)):
    d = CANDS[c]
    base = {"clip": d["clip"], "keep": d["keep"], "edge": [0.5, 0.75]}
    bake("v%s_loop" % c, dict(base, frames=d["frames"], loop_blend=d["blend"], dens_scale=1.0, fade_top=0.3))
    bake("v%s_loop2" % c, dict(base, frames=d["frames"], loop_blend=d["blend"], dens_scale=0.7, fade_top=0.5))
    bake("v%s_loop3" % c, dict(base, frames=d["frames"], loop_blend=d["blend"], dens_scale=0.45, fade_top=0.7))
    bake("v%s_tell" % c, dict(TELL, edge=[0.5, 0.75], fps=10, loop=False))
    bake("v%s_burst" % c, dict(base, frames=d["frames"][:8], reveal={"mode": "up", "frames": 7, "band": 3}, fps=12, loop=False))
    bake("v%s_end" % c, dict(base, frames=d["frames"][4:12], reveal={"mode": "off", "frames": 9, "band": 3}, fade_top=0.4, fps=10, loop=False))

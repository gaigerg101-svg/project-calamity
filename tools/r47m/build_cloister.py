"""Run 47 lane M: the Cloister (monster form) family's segment folders + clip files, same machinery as build_fall.py (assets/bosses/desire_r47/src/cloister/)."""
from __future__ import annotations
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import build_fall as bf  # noqa: E402

R = bf.R
FORM, PH = "monster", "cloister"
# ticks per clip (r15's own): m_windup 38, m_strike 30, grasp_recover 58, stoop_recover 56
SEGS: dict[str, dict] = {
    # the monster's crouch breath (753): ext for m_hurt / m_strike
    "cl_ih":    dict(take="mn_ih1", keep=R(1, 15), pins=(753, 753), holds=[2] + [0] * 15 + [2], ticks=40, clip="m_hurt", kind="idle"),
    # m_windup: rear up 753 -> 860 (20 ticks), then the held rear breathes (18 ticks); ext = the rear loop
    "cl_w_up":  dict(take="mn_w1", even=8, keep=[2, 4, 5, 6, 7, 8, 9, 10], pins=(753, 860), holds=[2] + [0] * 8 + [2], ticks=20, clip="m_windup", nohalo_from=2),
    "cl_w_h":   dict(take="mn_wh1", keep=[1, 3, 5, 7, 9, 11], pins=(860, 860), holds=[2] + [0] * 6 + [4], ticks=18, clip="m_windup", hold_range=[0, 8], nohalo_from=0),
    "cl_w_hl":  dict(take="mn_wh1", keep=R(1, 11), pins=(860, 860), holds=[2] + [0] * 11 + [2], ticks=36, clip="m_windup", kind="idle", nohalo_from=0),
    # the kneel (223) after a grasp / stoop: breath, then the rise to the crawl (236)
    "cl_kn_h58": dict(take="kn_h1", even=10, keep=[2, 4, 6, 8, 10, 12, 14], pins=(223, 223), holds=[2] + [0] * 7 + [3], ticks=40, clip="grasp_recover", hold_range=[0, 12]),
    "cl_kn_h56": dict(take="kn_h1", even=10, keep=[2, 4, 6, 8, 10, 12, 14], pins=(223, 223), holds=[2] + [0] * 7 + [3], ticks=38, clip="stoop_recover", hold_range=[0, 12]),
    "cl_kn_up": dict(take="kn_up1", keep=R(3, 11), pins=(223, 236), holds=[1] + [0] * 9 + [2], ticks=18, clip="grasp_recover"),
    "cl_s236":  dict(take="ex236", keep=R(1, 11), pins=(236, 236), holds=[2] + [0] * 11 + [2], ticks=36, clip="grasp_recover", kind="idle"),
    "cl_s164":  dict(take="ex164", keep=R(1, 11), pins=(164, 164), holds=[2] + [0] * 11 + [2], ticks=36, clip="shed_recover", kind="idle"),
    # m_strike (30): 862 -> 863 (8), 863 -> 864 (9), 864 -> 753 (13); ends on 753 = the crouch (ext cl_ih)
    "cl_s_c":   dict(take="ms_c2", keep=[2, 4, 6], pins=(862, 863), holds=[1, 0, 0, 0, 1], ticks=8, clip="m_strike"),
    "cl_s_d":   dict(take="ms_d1", keep=[2, 3, 4], pins=(863, 864), holds=[1, 0, 0, 0, 2], ticks=9, clip="m_strike"),
    "cl_s_b":   dict(take="ms_b1", keep=[2, 4, 6, 8, 10], pins=(864, 753), holds=[2, 0, 0, 0, 0, 0, 1], ticks=13, clip="m_strike"),
    # shed_recover (44) / rain_recover (36): the crouch breathes, then rises to the crawl stance 164 (ext cl_s164)
    "cl_ih_sr": dict(take="mn_ih1", keep=[1, 3, 5, 7, 9, 11, 13, 15], pins=(753, 753), holds=[2] + [0] * 8 + [2], ticks=28, clip="shed_recover", hold_range=[0, 10]),
    "cl_ih_rr": dict(take="mn_ih1", keep=[2, 5, 8, 11, 14], pins=(753, 753), holds=[2] + [0] * 5 + [2], ticks=20, clip="rain_recover", hold_range=[0, 7]),
    "cl_rc164": dict(take="rc164a", even=9, keep=R(3, 11), pins=(753, 164), holds=[1] + [0] * 9 + [1], ticks=16, clip="shed_recover"),
}
# STAGED (the lead 16:15): short calls through r15's own in-between drawings; 2 new drawings per hop at equal pose steps
SEGS.update({
    "cl_wh_1": dict(take="mh1", even=2, pins=(753, 858), holds=[1, 0, 0, 1], ticks=7, clip="m_windup", nohalo_from=1),
    "cl_wh_2": dict(take="mh2", even=2, pins=(858, 859), holds=[1, 0, 0, 1], ticks=7, clip="m_windup"),
    "cl_wh_3": dict(take="mh3", even=2, pins=(859, 860), holds=[1, 0, 0, 1], ticks=6, clip="m_windup"),
    "cl_kh_1": dict(take="kh1", even=2, pins=(223, 230), holds=[1, 0, 0, 1], ticks=5, clip="grasp_recover"),
    "cl_kh_2": dict(take="kh2", even=2, pins=(230, 232), holds=[1, 0, 0, 1], ticks=5, clip="grasp_recover"),
    "cl_kh_3": dict(take="kh3", even=2, pins=(232, 234), holds=[1, 0, 0, 1], ticks=4, clip="grasp_recover"),
    "cl_kh_4": dict(take="kh4", even=2, pins=(234, 236), holds=[1, 0, 0, 1], ticks=4, clip="grasp_recover"),
})


# scythe_recover (40): r15's 456/457/458 + 74, then the held low glide (74 -> 262: r15 shows 74/260/261/262 at 6 ticks each = three runs > 5) breathes for 22 ticks, then r15's own rise 263/264/265/164
SEGS.update({
    "cl_sc_a": dict(refs=[456, 457, 458], holds=[1, 1, 1], clip="scythe_recover"),
    "cl_sc_h": dict(take="sc1", even=8, pins=(74, 262), holds=[1, 0, 0, 2], ticks=26, clip="scythe_recover", hold_range=[0, 10]),
    "cl_sc_b": dict(refs=[262, 263, 264, 265, 164], holds=[1, 3, 2, 3, 2], clip="scythe_recover"),
})


# m_hurt (14; the hero hits the monster all the time: 22 plays, 15.7 s of the census): r15's 196 197 405 754 753 + 2 new drawings in each big gap (staged: 197>405, 405>754)
SEGS.update({
    "cl_mh_a": dict(refs=[196, 197], holds=[2, 1], clip="m_hurt"),
    "cl_mh_b": dict(take="mu2", even=2, pins=(197, 405), holds=[1, 0, 0, 1], ticks=4, clip="m_hurt"),
    "cl_mh_c": dict(take="mu3", even=2, pins=(405, 754), holds=[1, 0, 0, 1], ticks=4, clip="m_hurt"),
    "cl_mh_d": dict(refs=[754, 753], holds=[1, 2], clip="m_hurt"),
})


def clone(old: str, new: str, clip: str) -> None:
    SEGS[new] = {**SEGS[old], "clip": clip}


clone("cl_ih", "cl_ih_hurt", "m_hurt")
clone("cl_ih", "cl_ih_str", "m_strike")
del SEGS["cl_ih"]
for _i in range(1, 5):
    clone("cl_kh_%d" % _i, "cl_kh_%ds" % _i, "stoop_recover")
clone("cl_s236", "cl_s236_g", "grasp_recover")
clone("cl_s236", "cl_s236_s", "stoop_recover")
del SEGS["cl_s236"]
for _c, _t in (("shed_recover", "shed"), ("rain_recover", "rain"), ("rake_back_recover", "rake"), ("scythe_recover", "scythe")):
    clone("cl_s164", "cl_s164_" + _t, _c)
del SEGS["cl_s164"]
clone("cl_rc164", "cl_rc164_sh", "shed_recover")
clone("cl_rc164", "cl_rc164_rn", "rain_recover")
del SEGS["cl_rc164"]
CLIPS: dict[str, dict] = {
    "m_hurt": dict(segs=["cl_mh_a", "cl_mh_b", "cl_mh_c", "cl_mh_d"], ext="cl_ih_hurt"),
    "m_windup": dict(segs=["cl_wh_1", "cl_wh_2", "cl_wh_3", "cl_w_h"], ext="cl_w_hl", loop=False),  # r15 says loop:true: the tell outlasting 38 ticks re-rears from the crouch; false + ext = the rear breathes (F allows it with an ext)
    "grasp_recover": dict(segs=["cl_kn_h58", "cl_kh_1", "cl_kh_2", "cl_kh_3", "cl_kh_4"], ext="cl_s236_g"),
    "stoop_recover": dict(segs=["cl_kn_h56", "cl_kh_1s", "cl_kh_2s", "cl_kh_3s", "cl_kh_4s"], ext="cl_s236_s"),
    "m_strike": dict(segs=["cl_s_c", "cl_s_d", "cl_s_b"], ext="cl_ih_str"),
    "shed_recover": dict(segs=["cl_ih_sr", "cl_rc164_sh"], ext="cl_s164_shed"),
    "rain_recover": dict(segs=["cl_ih_rr", "cl_rc164_rn"], ext="cl_s164_rain"),
    "rake_back_recover": dict(segs=[], ext="cl_s164_rake"),
    "scythe_recover": dict(segs=["cl_sc_a", "cl_sc_h", "cl_sc_b"], ext="cl_s164_scythe"),
}

if __name__ == "__main__":
    referenced = {x for c in CLIPS.values() for x in c["segs"] + ([c["ext"]] if c.get("ext") else [])}
    want = sys.argv[1:] or [x for x in SEGS if x in referenced]
    for sid in want:
        m = bf.build_seg(sid, SEGS[sid], PH, FORM)
        print(sid, "n", m["n"], "ticks", sum(m["holds"]), "seq", len(m["sequence"]))
    for c, s in CLIPS.items():
        need = s["segs"] + ([s["ext"]] if s.get("ext") else [])
        if all((bf.OUT / PH / x / "seg.json").exists() for x in need):
            bf.build_clip(c, s, PH, FORM)
    if not sys.argv[1:]:
        import shutil
        for d in (bf.OUT / PH).iterdir():
            if d.is_dir() and d.name not in referenced and d.name.startswith(("fall_", "cl_")):  # only M's own folders (A's glide_loop / crawl_loop live beside them)
                shutil.rmtree(d)

"""Run 47 lane A: build every Hall segment folder and clip file from the raw takes (deterministic: rerun after any change to clean_desire.py).

  python tools/r47/build_hall.py [seg_id ...]          (no args: every segment and every clip)

Raw takes: assets/wip/r47a/takes/<take>/f<i>.png (tools/r47/jobs_a.json lists the PixelLab jobs; `clean_desire.py fetchjobs` downloads them).
Segments are split at the clip's key poses and pinned on r15 atlas drawings (look C): see docs/goal47/ITER_A.md for the design of each clip.
Output: assets/bosses/desire_r47/src/hall/<seg>/{frames.png, glow.png, seg.json, sheet3x.png, sequence_strip.png} + <clip>.clip.json
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

OUT = CD.DEFAULT_OUT
# seg id: (take, clip, pin_first, pin_last, options)
SEGS: dict[str, tuple[str, str, int, int, dict[str, str]]] = {
    # p1_idle (64 ticks, a loop): the model's own calm breath, 15 new drawings x 4 ticks
    "idle_loop": ("idle_t2", "p1_idle", 103, 103, {"loop": "", "ticks": "64", "kind": "idle", "ramp-clip": "p1_idle"}),
    # p1_drift (48 ticks, a loop; 20 % of the Hall's fight time): r15's six drawings are near-copies of one pose; the model's calm glide, 12 drawings x 4 ticks
    # SHIPPED (the lead 17:00): calm_a = the take's first half (hair upright -> ~45 degrees back) forward then back; the full 90-degree swing (t4) is the alternative: --drift=t4
    "drift_loop": ("drift_t4", "p1_drift", 768, 768, {"loop": "", "pingpong": "", "keep": "0,1,2,3,4,5", "ticks": "48", "kind": "idle", "ramp-clip": "p1_drift"}),
    # p1_transform (232 ticks, r15 untouched): its last drawing 753 (the Hunger crouched on all fours) was held ~45 ticks after the clip; ext = a breathing loop on it
    # RESERVE (see CLIPS): "tf_ext": ("tf_ext_t1", "p1_transform", 753, 753, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_transform"}),
    # p1_stagger (90 ticks): the buckle 114 -> 588 -> the limp hang 115 (24), the hanging breath 115 -> 115 (56, 15 new drawings; r15 held three near-copies 11 ticks each), the pull up 115 -> 592 (10)
    "st1a": ("st1a_t1", "p1_stagger", 114, 588, {"loop": "", "keep": "0,1,2,3,4,5", "holds": "3,2,2,2,2,2,3", "ramp-clip": "p1_stagger"}),
    "st1b": ("st1b_t1", "p1_stagger", 588, 115, {"loop": "", "keep": "0", "holds": "4,4", "ramp-clip": "p1_stagger"}),
    "st2": ("st2_t1", "p1_stagger", 115, 115, {"ticks": "56", "end-holds": "4,4", "kind": "idle", "hold-range": "1,16", "ramp-clip": "p1_stagger"}),
    "st3": ("st3_t1", "p1_stagger", 115, 592, {"skip-first": "", "keep": "2,3,4,5,6", "holds": "1,2,2,2,2,1", "ramp-clip": "p1_stagger"}),
    # p1_cast_a (40 ticks): the windup 0-18 (103 -> the arm-up key pose 108), the held pose 18-40 (a breathing loop on 108, also its ext)
    # take 2 (picked by eye over take 1): an anticipation (the body bows forward, the arm tucks), then the arm sweeps up to the key pose
    "ca_wind": ("cawind_t2", "p1_cast_a", 103, 108, {"loop": "", "keep": "0,2,4,6", "holds": "3,4,4,4,3", "ramp-clip": "p1_cast_a"}),
    "ca_hold": ("cahold_t1", "p1_cast_a", 108, 108, {"stride": "2", "ticks": "22", "end-holds": "3,3", "kind": "idle", "hold-range": "1,5", "ramp-clip": "p1_cast_a"}),
    # p1_cast_a_release (10 ticks): the snap, then the post-release float as its ext (560 -> 560)
    "ca_rel_ext": ("caext_t1", "p1_cast_a_release", 560, 560, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_cast_a_release"}),
    # p1_cast_recover (30 ticks): the sag-in 573 -> 111 (6 ticks), the deep sag held with breath + the rise 111 -> 570 (24 ticks)
    "rec_in": ("rec1_t1", "p1_cast_recover", 573, 111, {"loop": "", "keep": "0,1,2", "holds": "2,1,1,2", "ramp-clip": "p1_cast_recover"}),
    "rec_rise": ("rise_t1", "p1_cast_recover", 111, 570, {"keep": "0,1,2,3,4,5", "ticks": "24", "end-holds": "4,2", "ramp-clip": "p1_cast_recover"}),
    # the release flick 637 -> 560 (10 ticks): the arm swings down and forward and comes back up to the held pose (3 new drawings, 2 ticks each)
    "ca_rel": ("ca_rel_t1", "p1_cast_a_release", 637, 560, {"keep": "0,1,2", "ticks": "10", "end-holds": "2,2", "ramp-clip": "p1_cast_a_release"}),
    # the hover that carries the recover when a move outlasts it (570 -> 570), the Fall's hv3 is M's
    "rec_ext": ("rec_ext_t1", "p1_cast_recover", 570, 570, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_cast_recover"}),
    # p1_cast_b (40 ticks): the wings swing forward 103 -> 109, held and trembling (109 -> 109, also its ext), the release 638 -> 565
    "cb_wind": ("cbwind_t1", "p1_cast_b", 103, 109, {"loop": "", "keep": "0,1,2,3,5", "ticks": "18", "end-holds": "3,0", "ramp-clip": "p1_cast_b"}),
    "cb_hold": ("cbhold_t1", "p1_cast_b", 109, 109, {"stride": "2", "ticks": "22", "end-holds": "3,3", "kind": "idle", "hold-range": "1,5", "ramp-clip": "p1_cast_b"}),
    "cb_rel": ("cb_rel_t1", "p1_cast_b_release", 638, 565, {"keep": "0,1,2", "ticks": "10", "end-holds": "2,2", "ramp-clip": "p1_cast_b_release"}),
    # p1_cast_c (44 ticks): the windup 0-20 staged through r15's own in-betweens 566 / 567 / 568 (one short call per hop), the summon pose held 20-44
    "cw1": ("cw1_t1", "p1_cast_c", 103, 566, {"loop": "", "keep": "1", "holds": "2,2", "ramp-clip": "p1_cast_c"}),
    "cw2": ("cw2_t1", "p1_cast_c", 566, 567, {"loop": "", "keep": "1", "holds": "3,2", "ramp-clip": "p1_cast_c"}),
    "cw3": ("cw3_t1", "p1_cast_c", 567, 568, {"loop": "", "keep": "1", "holds": "3,2", "ramp-clip": "p1_cast_c"}),
    "cw4": ("cw4_t1", "p1_cast_c", 568, 110, {"loop": "", "keep": "1", "holds": "3,3", "ramp-clip": "p1_cast_c"}),
    "cc_hold24": ("cchold_t1", "p1_cast_c", 110, 110, {"stride": "2", "ticks": "24", "end-holds": "2,2", "kind": "idle", "ramp-clip": "p1_cast_c"}),
    # p1_lunge_windup (44 ticks): the coil 0-20 (103 -> 575 -> toward 112), the held coil 20-44 (a loop on 772)
    "lw1": ("lw1_t1", "p1_lunge_windup", 103, 575, {"loop": "", "keep": "0,1", "holds": "4,4,4", "ramp-clip": "p1_lunge_windup"}),
    "lw2": ("lw2_t1", "p1_lunge_windup", 575, 112, {"loop": "", "skip-first": "", "keep": "2,4,6", "holds": "3,3,2", "ramp-clip": "p1_lunge_windup"}),
    "lh": ("lh_t1", "p1_lunge_windup", 772, 772, {"stride": "2", "ticks": "24", "end-holds": "3,3", "kind": "idle", "ramp-clip": "p1_lunge_windup"}),
    # p1_lunge_recover (36 ticks): 579 -> 103 in one call (the model has time to settle); ext = the calm stance hover (103 -> 103)
    "lr": ("lr_t1", "p1_lunge_recover", 579, 103, {"stride": "2", "ticks": "36", "end-holds": "4,4", "ramp-clip": "p1_lunge_recover"}),
    "stance_ext": ("stance_ext_t1", "p1_lunge_recover", 103, 103, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_idle"}),
    # p1_hurt (10 ticks, 36 plays): r15's own flinch drawings + the reel ext on 583
    "hurt_ext": ("hurt_ext_t1", "p1_hurt", 583, 583, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_hurt"}),
    # p1_cast_c_hold (32 ticks, a loop) and the post-release float of p1_cast_c_release (572 -> 572)
    "cc_hold": ("cchold_t1", "p1_cast_c_hold", 110, 110, {"loop": "", "stride": "2", "ticks": "32", "kind": "idle", "ramp-clip": "p1_cast_c_hold"}),
    "cc_rel_ext": ("ccext_t1", "p1_cast_c_release", 572, 572, {"ext": "", "stride": "2", "ticks": "24", "end-holds": "1,1", "ramp-clip": "p1_cast_c_release"}),
}
# p1_drift variants (the lead, 16:50: the hair swings ~90 degrees every 0.8 s while the body barely moves; a calmer one may ship): python tools/r47/build_hall.py --drift=calm_a drift_loop
DRIFT_ALTS: dict[str, tuple[str, str, int, int, dict[str, str]]] = {
    "t4": ("drift_t4", "p1_drift", 768, 768, {"loop": "", "ticks": "48", "kind": "idle", "ramp-clip": "p1_drift"}),
    # the same take's first half only (hair up -> half way back), played forward then back (the same drawings reversed: no new texture): a swing of ~half the arc
    "calm_a": SEGS["drift_loop"],
    # a new take asked for "a small slow arc" (drift_t5)
    "calm_b": ("drift_t5", "p1_drift", 768, 768, {"loop": "", "ticks": "48", "kind": "idle", "ramp-clip": "p1_drift"}),
}
# p1_idle variant, the same idea (python tools/r47/build_hall.py --idle=calm_a idle_loop): the first half of the take (hair upright -> half way back), forward then back
IDLE_ALTS: dict[str, tuple[str, str, int, int, dict[str, str]]] = {
    "t2": SEGS["idle_loop"],
    "calm_a": ("idle_t2", "p1_idle", 103, 103, {"loop": "", "pingpong": "", "keep": "0,1,2,3,4,5,6,7", "ticks": "64", "kind": "idle", "ramp-clip": "p1_idle"}),
}
# clip: (segments in play order, ext seg or "", loop, kind)
CLIPS: dict[str, tuple[list[str], str, bool, str]] = {
    "p1_idle": (["idle_loop"], "", True, "idle"),
    "p1_drift": (["drift_loop"], "", True, "idle"),
    "p1_stagger": (["st1a", "st1b", "st2", "st3"], "", False, "motion"),
    # "p1_transform": ([], "tf_ext", False, "motion"),  # RESERVE, not shipped: the clip check measures the whole r15 clip (a hold of 9 in its own drawings), an ext alone cannot make it pass
    "p1_cast_a": (["ca_wind", "ca_hold"], "ca_hold", False, "motion"),
    "p1_cast_a_release": (["ca_rel"], "ca_rel_ext", False, "motion"),
    "p1_cast_recover": (["rec_in", "rec_rise"], "rec_ext", False, "motion"),
    "p1_cast_b": (["cb_wind", "cb_hold"], "cb_hold", False, "motion"),
    "p1_cast_b_release": (["cb_rel"], "", False, "motion"),
    "p1_cast_c": (["cw1", "cw2", "cw3", "cw4", "cc_hold24"], "cc_hold24", False, "motion"),
    "p1_lunge_windup": (["lw1", "lw2", "lh"], "lh", False, "motion"),
    "p1_lunge_recover": (["lr"], "stance_ext", False, "motion"),
    "p1_hurt": ([], "hurt_ext", False, "motion"),
    "p1_cast_c_hold": (["cc_hold"], "", True, "idle"),
    "p1_cast_c_release": ([], "cc_rel_ext", False, "motion"),
}


def main(argv: list[str]) -> int:
    for a in argv[1:]:
        if a.startswith("--idle="):
            SEGS["idle_loop"] = IDLE_ALTS[a.split("=", 1)[1]]
        if a.startswith("--drift="):
            SEGS["drift_loop"] = DRIFT_ALTS[a.split("=", 1)[1]]
    want = {a for a in argv[1:] if not a.startswith("--")}
    for sid, (take, clip, pf, pl, opts) in SEGS.items():
        if want and sid not in want:
            continue
        take_dir = CD.TAKES / take
        meta = CD.build_segment(take_dir, sid, clip, "tall", pf, pl, dict(opts), OUT)
        d = OUT / "hall" / sid
        CD.sheet(d)
        CD.strip_png(d)
        print(f"{sid}: {meta['n']} new, holds {meta['holds']}, halo {meta['source']['halo']}")
    for clip, (segs, ext, loop, kind) in CLIPS.items():
        if want and not (set(segs) & want or ext in want):
            continue
        CD.write_clip(clip, "tall", segs, None, loop, kind, OUT, None, ext)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

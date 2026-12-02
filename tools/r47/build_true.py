"""Run 47 lane A, Block B: Desire's TRUE form on the fluidity bar. Takes -> cleaned segments -> clip.json, in assets/bosses/desire_r47/src/true/
(F's extend_atlas.py builds the second extension from them; assets/bosses/desire_true is closed and never edited).

  python tools/r47/build_true.py [clip ...]       (no names = every clip below; set_amber is tools/r47/build_amber.py, a recolour)

Every segment is pinned on desire_true's own drawings (the model's frames sit between two of them); drawings are addressed by desire_true's atlas index.
Ticks equal desire_true's own clip ticks; the holds below are per sequence entry (the new drawings and the pinned refs).
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

os.environ["R47_ATLAS"] = "true"
sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

OUT = CD.ROOT / "assets/bosses/desire_r47/src"
WITH_CATCH = "--with-catch" in sys.argv  # off by default: see reach()
RAMP = "62,63,64,65,69,70,71,0,19"  # every true segment snaps to the colours of these pinned drawings (+ its own pins)


def seg(take: str, sid: str, clip: str, a: int, b: int, **o: str) -> dict:
    opts = {"ramp-idx": RAMP, "take-name": take, **o}
    jobs = json.loads((CD.ROOT / "tools/r47/jobs_a.json").read_text(encoding="utf-8"))
    if take in jobs:
        opts["job"] = jobs[take]["job"]
        opts["seed"] = str(jobs[take]["seed"])
    return CD.build_segment(CD.TAKES / take, sid, clip, "true", a, b, opts, OUT)


def patch_tail(sid: str, refs: list[int], holds: list[int]) -> None:
    """Append pinned refs (and their holds) to a segment's sequence: a clip's last drawings that are existing key drawings (no model frames)."""
    p = OUT / "true" / sid / "seg.json"
    m = json.loads(p.read_text(encoding="utf-8"))
    m["sequence"] += [{"ref": r} for r in refs]
    m["holds"] += holds
    m["pin_last"] = refs[-1]
    p.write_text(json.dumps(m, separators=(",", ":")), encoding="utf-8")


def patch_head(sid: str, refs: list[int], holds: list[int]) -> None:
    """Prepend pinned refs (and their holds) to a segment's sequence: a clip's first drawings that are existing key drawings."""
    p = OUT / "true" / sid / "seg.json"
    m = json.loads(p.read_text(encoding="utf-8"))
    m["sequence"] = [{"ref": r} for r in refs] + m["sequence"]
    m["holds"] = holds + m["holds"]
    m["pin_first"] = refs[0]
    p.write_text(json.dumps(m, separators=(",", ":")), encoding="utf-8")


def downed() -> None:
    # true_downed is a data loop of 32 ticks (a 0.53 s cycle: a shiver when the player stares at it through the choice). Now: its own 32 ticks play once (62, six model drawings, 62:
    # the settle after the impact), then the ext loop turns for ever (DesireVisual: a finished clip cycles its ext): a slow breath, 15 model drawings x 6 ticks = 90 ticks
    seg("td_t1", "td", "true_downed", 62, 62, keep="1,3,5,7,9,11", holds="4,4,4,4,4,4,4,4", kind="idle")
    seg("td_t1", "td_ext", "true_downed", 62, 62, ext="", ticks="90", **{"end-holds": "1,1"})
    CD.write_clip("true_downed", "true", ["td"], None, False, "idle", OUT, ext="td_ext")


def impact() -> None:
    # 39 -> 63 -> 64 -> 65 -> 62, one model in-between between each pair of the three hits, three settling drawings into the limp pose: 30 ticks
    seg("ti_a_t3", "ti_a", "true_impact", 39, 63, keep="1", holds="3,2,3")
    seg("ti_b_t1", "ti_b", "true_impact", 63, 64, keep="1", holds="2,3", **{"skip-first": ""})
    seg("ti_c_t1", "ti_c", "true_impact", 64, 65, keep="1", holds="2,3", **{"skip-first": ""})
    seg("ti_d_t1", "ti_d", "true_impact", 65, 62, keep="0,1,2", holds="2,3,3,4", **{"skip-first": ""})
    CD.write_clip("true_impact", "true", ["ti_a", "ti_b", "ti_c", "ti_d"], None, False, "motion", OUT)


def spare_reach() -> None:
    # 62 -> 69 -> 70 -> 71 -> 0 -> 19 (model in-betweens), then the key drawings 20, 21, 22, 23: 50 ticks, no hold over 4
    seg("sr_a_t1", "sr_a", "true_spare_reach", 62, 69, keep="1,2", holds="4,3,3,3")
    seg("sr_b_t1", "sr_b", "true_spare_reach", 69, 70, keep="1", holds="3,3", **{"skip-first": ""})
    seg("sr_c_t1", "sr_c", "true_spare_reach", 70, 71, keep="1", holds="3,3", **{"skip-first": ""})
    seg("sr_d_t1", "sr_d", "true_spare_reach", 71, 0, keep="0", holds="4,4", **{"skip-first": ""})
    seg("sr_e_t1", "sr_e", "true_spare_reach", 0, 19, keep="1", holds="3,3", **{"skip-first": ""})
    patch_tail("sr_e", [20, 21, 23], [3, 3, 5])  # 22 is a near twin of 23 (2.1 %: under the meter's 4 % floor as a neighbour): left out
    CD.write_clip("true_spare_reach", "true", ["sr_a", "sr_b", "sr_c", "sr_d", "sr_e"], None, False, "motion", OUT)


def impact_ground() -> None:
    # the crumple 40..46 (key drawings), two model drawings settling 46 -> 47, then 47: 30 ticks, no hold over 4 (47 was held 7)
    seg("gi_t1", "gi", "true_impact_ground", 46, 47, keep="1,2", holds="4,2,2,4")
    patch_head("gi", [40, 41, 42, 43, 44, 45], [2, 2, 3, 3, 4, 4])
    CD.write_clip("true_impact_ground", "true", ["gi"], None, False, "motion", OUT)


def spare_reach_ground() -> None:
    # 47, the reach-up drawings 55..60 (key), 61 -> two model drawings -> 19, then 20, 21, 23: 42 ticks (hold 8 and a near-twin step before)
    seg("sg_t1", "sg", "true_spare_reach_ground", 61, 19, keep="1,2", holds="3,3,3,3")
    patch_head("sg", [47, 55, 56, 57, 58, 59, 60], [3] * 7)
    patch_tail("sg", [20, 21, 23], [3, 3, 3])
    CD.write_clip("true_spare_reach_ground", "true", ["sg"], None, False, "motion", OUT)


def form_shift() -> None:
    # 9 .. 13 with a model drawing between each pair of the tumble/curl/uncurl key drawings, 17 (the legs going to wisps, a near twin of 13: 13 + 17 = 5 ticks),
    # 17 -> 14 -> 15 -> 16 with a model drawing between each: 48 ticks, no hold over 5
    seg("fs_a_t1", "fs_a", "true_form_shift", 9, 10, keep="1", holds="3,3,3")
    seg("fs_b_t1", "fs_b", "true_form_shift", 10, 11, keep="1", holds="3,3", **{"skip-first": ""})
    seg("fs_c_t1", "fs_c", "true_form_shift", 11, 12, keep="1", holds="3,3", **{"skip-first": ""})
    seg("fs_d_t1", "fs_d", "true_form_shift", 12, 13, keep="1", holds="3,2", **{"skip-first": ""})
    patch_tail("fs_d", [17], [3])  # 18 is a 3 % step from 17 (under the meter's 4 % floor as a neighbour, over its 2 % twin rule): left out
    seg("fs_e_t1", "fs_e", "true_form_shift", 18, 14, keep="1", holds="3,3", **{"skip-first": ""})
    seg("fs_f_t1", "fs_f", "true_form_shift", 14, 15, keep="1", holds="3,3", **{"skip-first": ""})
    seg("fs_g_t1", "fs_g", "true_form_shift", 15, 16, keep="1", holds="3,4", **{"skip-first": ""})
    CD.write_clip("true_form_shift", "true", ["fs_a", "fs_b", "fs_c", "fs_d", "fs_e", "fs_f", "fs_g"], None, False, "motion", OUT)


def reach_hold() -> None:
    # true_reach_hold = 23 <-> 22 on 6 ticks (near twins: a 5 Hz toggle). Its own 12 ticks play once (r15's), then the ext loop: a breath on the reach (22 -> 22)
    seg("rh_t1", "rh_ext", "true_reach_hold", 22, 22, ext="", stride="2", ticks="32", **{"end-holds": "1,1"})
    CD.write_clip("true_reach_hold", "true", [], None, False, "idle", OUT, ext="rh_ext")


def reach() -> None:
    # true_reach (22 ticks, the opening's catch hands) = 19, a, 20, b, 21, c, 23 (22 is a 2 % twin of 23: left out); catch (30 ticks) = the same 22 ticks + two breath drawings
    # `catch` is NOT built by default (the lead, 19:00: the opening is outside Run 47 and stays Run 37's exactly; NEXT, a GG question): `reach(with_catch=True)` writes it
    for clip, pre in (("true_reach", "cr"),) + ((("catch", "ca"),) if WITH_CATCH else ()):
        seg("cr_a_t1", pre + "_a", clip, 19, 20, keep="1", holds="3,3,3")
        seg("cr_b_t1", pre + "_b", clip, 20, 21, keep="1", holds="3,3", **{"skip-first": ""})
        seg("cr_c_t1", pre + "_c", clip, 21, 23, keep="1", holds="3,4", **{"skip-first": ""})
    CD.write_clip("true_reach", "true", ["cr_a", "cr_b", "cr_c"], None, False, "motion", OUT)
    if WITH_CATCH:
        seg("rh_t1", "ca_t", "catch", 22, 22, keep="1,5", holds="4,4", loop="", **{"skip-first": ""})
        CD.write_clip("catch", "true", ["ca_a", "ca_b", "ca_c", "ca_t"], None, False, "motion", OUT)


CLIPS = {"reach": reach, "reach_hold": reach_hold, "downed": downed, "impact": impact, "spare_reach": spare_reach, "impact_ground": impact_ground, "spare_reach_ground": spare_reach_ground, "form_shift": form_shift}


def main(argv: list[str]) -> int:
    names = [a for a in argv[1:] if not a.startswith("--")] or list(CLIPS)
    for n in names:
        CLIPS[n]()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

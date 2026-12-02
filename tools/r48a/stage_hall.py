"""Run 48 lane A item 3: the Hall's last jumps, each staged through one more in-between (one pinned animate_image_pixminimax call a hop,
both ends pinned on the two drawings it joins, 4 frames, 1 gen; tools/r48a/jobs_a.json).

A staged segment is rebuilt by Run 47's own builder (tools/r47/clean_desire.build_segment: the same Cleaner, ramp, halo re-stamp + track,
sockets, outline) from a COMBINED take: the segment's own raw take frames with the picked frame of each hop take spliced between the two
drawings it joins. The pins, the segment ids and the clip's ticks are unchanged (only the holds are re-split); tools/r47f/extend_atlas.py builds
the atlas from src as before. Rebuilding an untouched segment with tools/r47/build_hall.py is byte-identical (checked 19:29), so the only change
is the spliced drawings.

  python tools/r48a/stage_hall.py fetch               download every job of tools/r48a/jobs_a.json into assets/wip/r48a/takes/<hop>/f0..f4
  python tools/r48a/stage_hall.py score               each hop take's model frames f1..f3 against its two ends (the meter's _diff): the pick
  python tools/r48a/stage_hall.py build [seg ...]     rebuild the staged segments into assets/bosses/desire_r47/src/hall/<seg>
  python tools/r48a/stage_hall.py sheets [seg ...]    3x sheet + 1x moving strip of each staged clip beside Run 47's (proofs/r48/a/hall/)
"""
from __future__ import annotations

import json
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import build_hall as BH  # noqa: E402
import clean_desire as CD  # noqa: E402
import fluid_meter as FM  # noqa: E402

JOBS = ROOT / "tools/r48a/jobs_a.json"
TAKES = ROOT / "assets/wip/r48a/takes"
PINS = ROOT / "assets/wip/r48a/pins"
OUT = CD.DEFAULT_OUT
PROOF = ROOT / "proofs/r48/a/hall"

# seg id -> (the combined take as [("own", k) = the segment's raw take frame f<k> | ("hop", name) = the picked frame of a hop take], new holds)
# The first and the last entry are the take's own pinned frames (load_take drops them: first=1, drop_last=1).
STAGED: dict[str, tuple[list[tuple[str, int | str]], str]] = {
    # p1_cast_b_release (10 ticks): 638 (2) | 936 937 938 (2 each) | 565 (2)  ->  638 (2) | m 936 m 937 m 938 (1 each) | 565 (2)
    "cb_rel": ([("own", 0), ("hop", "cbr1"), ("own", 1), ("hop", "cbr2"), ("own", 2), ("hop", "cbr3"), ("own", 3), ("own", 4)], "2,1,1,1,1,1,1,2"),
    # p1_cast_c windup hops through r15's 566 / 567: 566 (3) 940 (2) | 567 (3) 941 (2)  ->  566 (2) m 940 m (1 each) | 567 (2) m (1) 941 (2)
    # (the hop 940 -> 567: take cw2b came back stalled on 940, 29-59 % from 940 and 78-81 % from 567: not used; the second take cw2b2 moves: f2 71/62 %)
    "cw2": ([("own", 0), ("hop", "cw2a"), ("own", 2), ("hop", "cw2b2"), ("own", 4)], "2,1,1,1"),
    "cw3": ([("own", 0), ("hop", "cw3a"), ("own", 2), ("own", 4)], "2,1,2"),
    # p1_cast_recover sag-in (6 ticks): 573 (2) 955 (1) 956 (1) 957 (2)  ->  573 m 955 m 956 957 (1 each)
    "rec_in": ([("own", 0), ("hop", "reca"), ("own", 1), ("hop", "recb"), ("own", 2), ("own", 3), ("own", 4)], "1,1,1,1,1,1"),
    # p1_cast_recover rise (24 ticks): 111 (4) | 958..963 (3 each) | 570 (2)  ->  111 (4) | 958..963 m (18 over 7) | 570 (2)
    "rec_rise": ([("own", 0), ("own", 1), ("own", 2), ("own", 3), ("own", 4), ("own", 5), ("own", 6), ("hop", "rise"), ("own", 8)], ""),
    # p1_stagger buckle (16 ticks): 114 (3) s0..s5 (2,2,2,2,2,3)  ->  114 (2) m s0 (2) s1 m s2 m s3 s4 s5: every Run 47 drawing keeps its start tick
    "st1a": ([("own", 0), ("hop", "st1a_h1"), ("own", 1), ("own", 2), ("hop", "st1a_h2"), ("own", 3), ("hop", "st1a_h3"), ("own", 4), ("own", 5), ("own", 6),
              ("own", 8)], "2,1,2,1,1,1,1,2,2,3"),
    # p1_stagger pull-up (10 ticks, skip-first: st2 ends on 115): s0..s4 (1,2,2,2,2) 592 (1)  ->  m s0 m s1 s2 s3 m s4 (1,1,1,1,1,1,1,2) 592 (1, same start)
    # (the two 71-72 % steps s1 -> s2 -> s3 are left: no tick is left to stage them)
    "st3": ([("own", 0), ("hop", "st3_h1"), ("own", 3), ("hop", "st3_h2"), ("own", 4), ("own", 5), ("own", 6), ("hop", "st3_h3"), ("own", 7), ("own", 8)],
            "1,1,1,1,1,1,1,2,1"),
}
# Block B (not yet built: `build --b st3`): the first pull-up step 115 -> st3_h1 (80 %) gets a second in-between from s4's spare tick (st3_h0: 115 -> the cleaned h1)
STAGED_B: dict[str, tuple[list[tuple[str, int | str]], str]] = {
    # cast_c: 567 (2) cw3a (1) 941 (2) -> 567 (2) cw3a (1) m (1) 941 (1): the cw3a -> 941 step was 74 % (cw3b: the cleaned cw3a -> 941)
    "cw3": ([("own", 0), ("hop", "cw3a"), ("hop", "cw3b"), ("own", 2), ("own", 4)], "2,1,1,1"),
    # p1_lunge_windup: lw1 ends on its 2nd new drawing (4 ticks), lw2 starts on another take's drawing (skip-first): an 85 % join. One in-between at lw2's
    # start (lwj: lw1 cell 1 -> lw2 cell 0), lw2's 8 ticks re-split 2,2,2,2
    "lw2": ([("own", 0), ("hop", "lwj"), ("own", 3), ("own", 5), ("own", 7), ("own", 8)], "2,2,2,2"),
    # Block B 2 (holds of 3-4 ticks): the stagger's slack-in 588 (4) st1b_0 (4) -> 588 (2) m (2) st1b_0 (2) m (2) (the hang 115 starts on the same tick)
    "st1b": ([("own", 0), ("hop", "st1b_h1"), ("own", 1), ("hop", "st1b_h2"), ("own", 2)], "2,2,2,2"),
    # cast_b's wind-up: 103 (3) n0..n4 (3 each) -> 103 (3) n0 (3) n1 (2) m (2) n2 (2) m (2) n3 (2) n4 (2)
    "cb_wind": ([("own", 0), ("own", 1), ("own", 2), ("hop", "cbw_h1"), ("own", 3), ("hop", "cbw_h2"), ("own", 4), ("own", 6), ("own", 7)], "3,3,2,2,2,2,2,2"),
    # FREE in-betweens: Run 47 kept every 2nd frame of some takes (stride / keep): the frame between two kept ones is the same take's own in-between
    # (no generation, the same texture). p1_lunge_recover: 579 (4) f1 (4) f3 (4) ... -> 579 (2) hop (2) f1 (2) f2 (2) f3 (4) ...: every later start kept
    "lr": ([("own", 0), ("hop", "lrh"), ("own", 1), ("own", 2), ("own", 3), ("own", 5), ("own", 7), ("own", 9), ("own", 11), ("own", 13), ("own", 15),
            ("own", 16)], "2,2,2,2,4,4,4,3,3,3,3,4"),
    # p1_cast_a's wind-up: 103 (3) f1 (4) f3 (4) f5 (4) f7 (3) -> 103 (3) f1 (2) f2 (2) f3 (4) f5 (4) f7 (3)
    "ca_wind": ([("own", 0), ("own", 1), ("own", 2), ("own", 3), ("own", 5), ("own", 7), ("own", 8)], "3,2,2,4,4,3"),
    # (p1_cast_c's cw4: its free frame f1 is 12 % from f2, a near twin: 568 > f1 stays 77 %. Not used.)
    # so one hop instead: 568 (3) f2 (3) -> 568 (2) hop (1) f2 (3) (f2 keeps its start tick)
    "cw4": ([("own", 0), ("hop", "cw4h"), ("own", 2), ("own", 4)], "2,1,3"),
    # p1_lunge_windup's coil: 103 (4) f1 (4) f2 (4) -> 103 (4) f1 (2) hop (2) f2 (4)
    "lw1": ([("own", 0), ("own", 1), ("hop", "lw1h"), ("own", 2), ("own", 4)], "4,2,2,4"),
    "st3": ([("own", 0), ("hop", "st3_h0"), ("hop", "st3_h1"), ("own", 3), ("hop", "st3_h2"), ("own", 4), ("own", 5), ("own", 6), ("hop", "st3_h3"), ("own", 7),
             ("own", 8)], "1,1,1,1,1,1,1,1,1,1"),
}
# NEW segments (a clip Run 47 left on r15's drawings): sid -> (clip, pin_first, pin_last, opts, parts); the parts are hop takes only
# ("hopA" = the take's own f0 = the pinned first drawing, "hop" = its picked middle frame, "hopB" = its last frame); p1_hurt keeps 582 on tick 4 and 583 on 7
NEW_SEGS: dict[str, tuple[str, int, int, dict[str, str], list[tuple[str, str]]]] = {
    "hu1": ("p1_hurt", 114, 582, {"loop": "", "holds": "3,1", "ramp-clip": "p1_hurt"}, [("hopA", "hu1"), ("hop", "hu1"), ("hopB", "hu1")]),
    "hu2": ("p1_hurt", 582, 583, {"holds": "2,1,3", "ramp-clip": "p1_hurt"}, [("hopA", "hu2"), ("hop", "hu2"), ("hopB", "hu2")]),
}
NEW_CLIPS: dict[str, tuple[list[str], str]] = {"p1_hurt": (["hu1", "hu2"], "hurt_ext")}
CLIP_OF = {"cb_rel": "p1_cast_b_release", "cw2": "p1_cast_c", "cw3": "p1_cast_c", "rec_in": "p1_cast_recover", "rec_rise": "p1_cast_recover", "st1a": "p1_stagger", "st3": "p1_stagger"}


def jobs() -> dict:
    return json.loads(JOBS.read_text(encoding="utf-8"))


def fetch() -> None:
    for name, j in jobs().items():
        d = TAKES / name
        if (d / f"f{j['frames']}.png").exists():
            continue
        d.mkdir(parents=True, exist_ok=True)
        ok = 0
        for i in range(j["frames"] + 1):
            try:
                with urllib.request.urlopen(f"https://api.pixellab.ai/mcp/images/{j['job']}/download?index={i}", timeout=40) as r:
                    (d / f"f{i}.png").write_bytes(r.read())
                    ok += 1
            except Exception as e:  # 423 = not ready yet
                print(f"{name} f{i}: {getattr(e, 'code', e)}")
                break
        print(f"{name}: {ok}/{j['frames'] + 1}")


def _cell(path: Path) -> np.ndarray:
    return CD.place(Image.open(path), (0, 0))


# picks by eye where the number and the eye disagree (the diff saturates on Hall drawings): hu1's f1 swings the arms forward, against the knock-back
PICK_BY_EYE: dict[str, int] = {"hu1": 2}


def pick(name: str) -> tuple[int, list[tuple[int, float, float]]]:
    """The model frame (1..3) that sits most halfway between the hop's two ends: min of max(diff to A, diff to B); PICK_BY_EYE wins."""
    a = np.array(Image.open(PINS / f"{name}_a.png").convert("RGBA")) if (PINS / f"{name}_a.png").exists() else None
    j = jobs()[name]
    if a is None:
        a = _cell(TAKES / name / "f0.png")
    b = np.array(Image.open(PINS / f"{name}_b.png").convert("RGBA")) if (PINS / f"{name}_b.png").exists() else _cell(TAKES / name / f"f{j['frames']}.png")
    rows = []
    for k in range(1, j["frames"]):
        c = _cell(TAKES / name / f"f{k}.png")
        rows.append((k, FM._diff(a, c), FM._diff(c, b)))
    best = min(rows, key=lambda r: max(r[1], r[2]))
    return PICK_BY_EYE.get(name, best[0]), rows


def score() -> None:
    for name in jobs():
        if not (TAKES / name / "f1.png").exists():
            print(f"{name}: not fetched")
            continue
        k, rows = pick(name)
        a = np.array(Image.open(PINS / f"{name}_a.png").convert("RGBA"))
        b = np.array(Image.open(PINS / f"{name}_b.png").convert("RGBA"))
        print(f"{name}: direct {FM._diff(a, b):.1f} %  " + "  ".join(f"f{r[0]} {r[1]:.1f}/{r[2]:.1f}" for r in rows) + f"   pick f{k}")


def build(want: set[str]) -> None:
    table = dict(STAGED)
    if "--b" in sys.argv:
        table.update(STAGED_B)
    for sid, (parts, holds) in table.items():
        if want and sid not in want:
            continue
        take, clip, pf, pl, opts = BH.SEGS[sid]
        files: list[str] = []
        used: list[str] = []
        for kind, v in parts:
            if kind == "own":
                files.append(str(CD.TAKES / take / f"f{v}.png"))
            else:
                k, _ = pick(str(v))
                files.append(str(TAKES / str(v) / f"f{k}.png"))
                used.append(f"{v}:f{k}")
        o = dict(opts)
        o.pop("keep", None)
        o.pop("stride", None)
        if holds:
            o["holds"] = holds
            o.pop("ticks", None)
            o.pop("end-holds", None)
        o["take-name"] = f"{take}+" + "+".join(used)
        meta = CD.build_segment(Path(",".join(files)), sid, clip, "tall", pf, pl, o, OUT)
        d = OUT / "hall" / sid
        CD.sheet(d)
        CD.strip_png(d)
        print(f"{sid}: {meta['n']} new, holds {meta['holds']} (sum {sum(meta['holds'])}), hops {used}, halo {meta['source']['halo']}")
    if "--b" in sys.argv:
        for sid, (clip, pf, pl, opts, parts) in NEW_SEGS.items():
            if want and sid not in want:
                continue
            files = []
            for kind, name in parts:
                n = int(jobs()[name]["frames"])
                k = 0 if kind == "hopA" else (n if kind == "hopB" else pick(name)[0])
                files.append(str(TAKES / name / f"f{k}.png"))
            o = dict(opts)
            o["take-name"] = "+".join(f"{n}:{k}" for (k, n) in parts)
            meta = CD.build_segment(Path(",".join(files)), sid, clip, "tall", pf, pl, o, OUT)
            d = OUT / "hall" / sid
            CD.sheet(d)
            CD.strip_png(d)
            print(f"{sid} (new): {meta['n']} new, holds {meta['holds']} (sum {sum(meta['holds'])}), halo {meta['source']['halo']}")
        for clip, (segs, ext) in NEW_CLIPS.items():
            if want and not set(segs) & want:
                continue
            CD.write_clip(clip, "tall", segs, None, False, "motion", OUT, None, ext)
            print(f"{clip}: clip.json segments {segs} ext {ext}")


def main(argv: list[str]) -> int:
    cmd = argv[1] if len(argv) > 1 else "score"
    want = {a for a in argv[2:] if not a.startswith("--")}
    if cmd == "fetch":
        fetch()
    elif cmd == "score":
        score()
    elif cmd == "build":
        build(want)
    else:
        raise SystemExit(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

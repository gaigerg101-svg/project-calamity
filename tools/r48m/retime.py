"""Run 48 M item 1 (REDTEAM 3): the five Cloister recover clips (REDTEAM 3's four + shed_recover, which the contract also names) start a new drawing on every key tick of the Run 17 contract
(data/bosses/desire_moves.json; tests/r17_b_hall_test.gd CLIPS), with the contract's hold range as the clip's r16.hold (the fight inserts or cuts
ticks there: DesireMoves._hold_range -> DesireVisual.r47_fit / tickmap_cut). Holds only: no drawing is added, removed or re-ordered, every clip keeps
its ticks (timing never changes). Each edit asserts the old holds first (one site); re-running it on re-timed files is a no-op.
A rebuild of the segments with tools/r47m/build_cloister.py (needs Run 47's untracked raw takes) must re-apply this file after it.
python tools/r48m/retime.py [--check]"""
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/bosses/desire_r47/src/cloister"
RISE = {  # the staged rise 223 -> 230 -> 232 -> 234 -> 236 (Run 47's four hops, 2 new drawings each): 16 ticks, a new drawing on the contract's +6 and +11
    "a": ([1, 2, 1, 1], [1, 1, 1, 1]), "b": ([1, 2, 1, 1], [1, 1, 1, 1]), "c": ([1, 1, 1, 1], [1, 1, 2, 1]), "d": ([1, 1, 1, 1], [1, 1, 1, 1])}
SEGS = {  # seg id -> (Run 47 holds, Run 48 holds)
    # grasp_recover 58: contract [0, 8, 42, 48, 53], hold [8, 42]: the kneel breath fills 0..41 (a new drawing on 8), the rise starts on 42
    "cl_kn_h58": ([2, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3, 3], [2, 3, 3, 4, 4, 4, 4, 4, 4, 4, 3, 2]),
    "cl_kh_1": RISE["a"], "cl_kh_2": RISE["b"], "cl_kh_3": RISE["c"], "cl_kh_4": RISE["d"],
    # stoop_recover 56: contract [0, 6, 40, 46, 51], hold [6, 40]: the same kneel (a new drawing on 6), the same rise from 40
    "cl_kn_h56": ([2, 4, 4, 4, 3, 3, 3, 3, 3, 3, 3, 3], [2, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3, 2]),
    "cl_kh_1s": RISE["a"], "cl_kh_2s": RISE["b"], "cl_kh_3s": RISE["c"], "cl_kh_4s": RISE["d"],
    # scythe_recover 40: contract [0, 6, 30, 35], hold [6, 30]: r15's 456/457/458 snap + 74 on 3, the low-glide breath gets a new drawing on 6
    "cl_sc_h": ([1, 3, 3, 3, 3, 3, 3, 3, 2, 2], [1, 2, 3, 3, 3, 3, 3, 3, 3, 2]),
    # rain_recover 36: contract [0, 6, 26, 31], hold [6, 26]: the crouch breath fills 0..25, the rise to the crawl starts on 26, a new drawing on 31
    "cl_ih_rr": ([2, 4, 3, 3, 3, 3, 2], [2, 4, 4, 4, 4, 4, 3]),
    "cl_rc164_rn": ([1, 3, 3, 3, 3, 2, 1], [1, 2, 3, 2, 1, 1, 1]),
    # shed_recover 44 (not in the test's list, in the contract: clip_check reads the contract now): [0, 6, 34, 39], hold [6, 34]; the same rise as the rain's
    "cl_ih_sr": ([2, 3, 3, 3, 3, 3, 3, 3, 3, 2], [2, 4, 4, 4, 4, 4, 3, 3, 3, 2]),
    "cl_rc164_sh": ([1, 3, 3, 3, 3, 2, 1], [1, 2, 3, 2, 1, 1, 1]),
}
CLIPS = {  # clip -> (Run 47 r16 in the clip.json, Run 48 r16 = the contract's starts + hold)
    "grasp_recover": ({"starts": [0, 37, 44, 49, 53]}, {"starts": [0, 8, 42, 48, 53], "hold": [8, 42]}),
    "stoop_recover": ({"starts": [0, 35, 42, 47, 51]}, {"starts": [0, 6, 40, 46, 51], "hold": [6, 40]}),
    "scythe_recover": ({"starts": [0, 3, 27]}, {"starts": [0, 6, 30, 35], "hold": [6, 30]}),
    "rain_recover": ({"starts": [0, 18]}, {"starts": [0, 6, 26, 31], "hold": [6, 26]}),
    "shed_recover": ({"starts": [0, 26]}, {"starts": [0, 6, 34, 39], "hold": [6, 34]}),
}


def _write(p: Path, j: dict) -> None:
    """The file's own compact format (Run 47's builder: no spaces after separators) and its own line end; LF only."""
    nl = "\n" if p.read_bytes().endswith(b"\n") else ""
    p.write_bytes((json.dumps(j, separators=(",", ":")) + nl).encode("utf-8"))


def main(argv: list[str]) -> int:
    check = "--check" in argv
    changed = 0
    for sid, (old, new) in SEGS.items():
        p = SRC / sid / "seg.json"
        j = json.loads(p.read_text(encoding="utf-8"))
        if j["holds"] == new:
            continue
        assert j["holds"] == old, f"{sid}: holds {j['holds']} are neither Run 47's {old} nor Run 48's {new}"
        assert len(new) == len(j["sequence"]) and min(new) >= 1
        changed += 1
        if not check:
            j["holds"] = new
            _write(p, j)
    for clip, (old, new) in CLIPS.items():
        p = SRC / f"{clip}.clip.json"
        j = json.loads(p.read_text(encoding="utf-8"))
        if j.get("r16") == new:
            continue
        assert j.get("r16") == old, f"{clip}: r16 {j.get('r16')} is neither Run 47's {old} nor Run 48's {new}"
        changed += 1
        if not check:
            j["r16"] = new
            _write(p, j)
    # every clip keeps its ticks
    for clip in CLIPS:
        j = json.loads((SRC / f"{clip}.clip.json").read_text(encoding="utf-8"))
        tot = sum(sum(json.loads((SRC / s / "seg.json").read_text(encoding="utf-8"))["holds"]) for s in j["segments"])
        assert check or tot == j["ticks"], f"{clip}: segments hold {tot}, the clip is {j['ticks']}"
    print(f"retime: {changed} file(s) {'to change' if check else 'changed'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

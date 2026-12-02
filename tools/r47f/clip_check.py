"""Run 47 lane F: THE CLIP CHECK. Every clip of the built extension (assets/bosses/desire_r47/desire_r47.json), measured on the numbers a person cannot see.

  python tools/r47f/clip_check.py [--ext=DIR] [--phases=hall,cloister,fall] [--clips=a,b] [--tickmaps=FILE.json] [--off=FILE.json]
                                  [--rot] [--md=FILE] [--json]

Per clip (its own drawn tick map, at tempo 1 and at the contract's faster tempo = half of its hold range cut by tickmap_cut):
  ticks      = the r15 clip's ticks (timing never changes); the first drawing is r15's (the CHAIN skip); the key poses show a NEW drawing on their tick: the
             RUN 17 CONTRACT's key ticks (data/bosses/desire_moves.json `starts`, what tests/r17_b_hall_test.gd holds a clip to) for a clip the contract names, the
             clip's own r16.starts only for one it does not (R48 M, REDTEAM 11: reading a segment json's own starts is how Run 47 shipped r17_b_hall_test red);
             and the clip's r16.hold is the contract's hold range (the fight inserts ticks at the contract's hold end and cuts inside the clip's own hold)
  meter      tools/r46/fluid_meter.py measure() on the clip's runs: the stretch before the hold range as `motion`, the hold range as `idle` (breathing drawings in a named
             range: >= 7.5 d/s, hold <= 12), the stretch after as `motion` (>= 12 d/s, hold <= 5), an ext loop as `idle`; the rotation scan only with --rot (slow)
  sockets    every extension drawing's sockets inside the r15-calibrated distance of an opaque pixel (hand_r/palm 1, chest 2, pelvis 3, wrist_r 3, head/hand_l/halo 4; feet exempt)
  glow       an extension drawing carries glow pixels when both pinned ends do (>= half the smaller of theirs)
  ext        the loop starts and ends on the clip's last drawing, and its longest hold is <= 12
With --tickmaps= (the game's own maps: `godot ... res://tools/r47f/dump_tickmaps.tscn -- --out=FILE`, one run with the rows ON, one OFF for --off=):
  as played  every contract move whose map shows an extension drawing: drawings/s and longest hold on the lead's census judge (tools/r47lead/census.py judge), the meter's
             pop count over the WHOLE move (a pop at the join between a new clip and an old neighbour shows here), and, for every hitbox rect, the contact drawings'
             opaque box (grown 2 px) enclosing the rect (the drawn hitbox rule of tests/r16_a_lunge_test.gd), each beside the OFF row.
Exit 0 = GREEN. Written to --md= when given (a table the head quotes).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r46"))
sys.path.insert(0, str(ROOT / "tools" / "r47lead"))
sys.path.insert(0, str(ROOT / "tools" / "r47f"))
import fluid_meter as fm  # noqa: E402
from census import is_idle, judge  # noqa: E402
from extend_atlas import SOCKET_LIMIT, snap_to_body  # noqa: E402

R15 = ROOT / "assets/bosses/desire_r15"
CONTRACT = ROOT / "data/bosses/desire_moves.json"
CELL = (160, 128)
ANCHOR = (79, 122)
COLS = 16
STEM = "desire_r47"
PHASE_ONLY: list[str] | None = None  # --mode=true: the true form's atlas (desire_true, cell 176x168, anchor [73, 156], 8 columns) and its extension under <ext>/true/


def set_mode(mode: str) -> Path | None:
    global R15, CELL, ANCHOR, COLS, STEM
    if mode == "true":
        R15, CELL, ANCHOR, COLS, STEM = ROOT / "assets/bosses/desire_true", (176, 168), (73, 156), 8, "desire_r47_true"
        return Path("true")
    return None


class Sheets:
    def __init__(self, ext_dir: Path):
        self.ext_dir = ext_dir
        self.meta15 = json.loads((R15 / "desire.json").read_text(encoding="utf-8-sig"))
        self.base = len(self.meta15["frame_names"])
        self.ext = json.loads((ext_dir / f"{STEM}.json").read_text(encoding="utf-8-sig"))
        self.cols_x = int(self.ext.get("atlas_cols", 16))
        self._img: dict[str, np.ndarray] = {}
        self.names = self.meta15["frame_names"] + self.ext["frame_names"]

    def _sheet(self, key: str) -> np.ndarray:
        if key not in self._img:
            path = {"b15": R15 / "desire.png", "g15": R15 / "desire_glow.png", "bx": self.ext_dir / f"{STEM}.png", "gx": self.ext_dir / f"{STEM}_glow.png"}[key]
            self._img[key] = np.array(Image.open(path).convert("RGBA")) if path.exists() else np.zeros((CELL[1], CELL[0], 4), np.uint8)
        return self._img[key]

    def cell(self, idx: int, glow: bool = False) -> np.ndarray:
        if idx < self.base:
            s, cols, j = self._sheet("g15" if glow else "b15"), COLS, idx
        else:
            s, cols, j = self._sheet("gx" if glow else "bx"), self.cols_x, idx - self.base
        x, y = (j % cols) * CELL[0], (j // cols) * CELL[1]
        return s[y:y + CELL[1], x:x + CELL[0]]

    def sockets(self, idx: int) -> dict:
        n = self.names[idx]
        return (self.ext["sockets"].get(n) if idx >= self.base else self.meta15["sockets"].get(n)) or {}

    def bbox(self, idx: int) -> tuple[int, int, int, int] | None:
        m = self.cell(idx)[..., 3] > 0
        ys, xs = np.where(m)
        if not len(xs):
            return None
        return int(xs.min()) - ANCHOR[0], int(ys.min()) - ANCHOR[1], int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)


def rle(m: list[int]) -> tuple[list[int], list[int]]:
    seq: list[int] = []
    holds: list[int] = []
    for i, x in enumerate(m):
        if i and x == m[i - 1]:
            holds[-1] += 1
        else:
            seq.append(x)
            holds.append(1)
    return seq, holds


def meter(sh: Sheets, name: str, m: list[int], kind: str, rot: bool) -> dict | None:
    seq, holds = rle(m)
    if len(seq) < 2:
        return None
    frames = [sh.cell(i) for i in seq]
    opts = {"kind": kind, "_seq": ",".join(str(i) for i in seq)}
    if not rot:
        opts["norot"] = "1"
    return fm.measure(name, frames, holds, opts)


def cut_map(m: list[int], hold: list[int], cut: int) -> list[int]:
    """DesireVisual.tickmap_cut: `cut` ticks dropped from the hold range only, spread over it."""
    if cut <= 0 or len(hold) < 2:
        return m
    h0, h1 = int(hold[0]), min(int(hold[1]), len(m))
    keep = max(1, (h1 - h0) - cut)
    return m[:h0] + [m[h0 + (i * (h1 - h0)) // keep] for i in range(keep)] + m[h1:]


def parts(m: list[int], hold: list[int]) -> list[tuple[str, list[int], str]]:
    """The clip cut into (label, ticks, kind): motion before the hold range, idle inside it, motion after."""
    if len(hold) == 2 and 0 <= hold[0] < hold[1] <= len(m):
        h0, h1 = int(hold[0]), int(hold[1])
        out = []
        if h0 > 0:
            out.append(("pre", m[:h0 + 1], "motion"))  # +1: the first drawing of the hold, so the join into it is measured
        out.append(("hold", m[h0:h1], "idle"))
        if h1 < len(m):
            out.append(("post", m[h1 - 1:], "motion"))
        return out
    return [("all", m, "motion")]


_contract: dict[str, dict] | None = None


def contract() -> dict[str, dict]:
    """R48 M: the Run 17 contract's clips: name -> {"ticks", "starts", "hold": [from, to) | []} from every {"clip", "starts"} entry of desire_moves.json
    (a move's frames.windup / strike / recovery; DesireMoves._hold_range reads the same `hold` index)."""
    global _contract
    if _contract is None:
        out: dict[str, dict] = {}

        def walk(o: object) -> None:
            if isinstance(o, dict):
                if "clip" in o and "starts" in o:
                    st = [int(x) for x in o["starts"]]
                    t = int(o.get("ticks", 0))
                    h = o.get("hold")
                    hr = [st[h], st[h + 1] if h + 1 < len(st) else t] if isinstance(h, int) and 0 <= h < len(st) else []
                    out[str(o["clip"])] = {"ticks": t, "starts": st, "hold": hr}
                for v in o.values():
                    walk(v)
            elif isinstance(o, list):
                for v in o:
                    walk(v)

        walk(json.loads(CONTRACT.read_text(encoding="utf-8-sig")) if CONTRACT.exists() else {})
        _contract = out
    return _contract


def fmt(r: dict | None) -> str:
    if r is None:
        return "-"
    return "%s %.1f/s h%d pop%d%s" % (r["result"], r["dps"], r["max_hold"], r["pop"], "" if r["result"] == "PASS" else " [" + ",".join(r["fails"]) + "]")


def check_clip(sh: Sheets, name: str, a: dict, rot: bool, fails: list[str], warns: list[str]) -> list[str]:
    m = [int(v) for v in a["tick_to_frame"]]
    a15 = sh.meta15["animations"][name]
    r16 = a.get("r16", {}) or {}
    hold = [int(x) for x in r16.get("hold", [])] if r16.get("hold") else []
    kind_idle = a.get("kind") == "idle" or (is_idle(name) and not hold)
    cells: list[str] = []
    if len(m) != len(a15["tick_to_frame"]):
        fails.append(f"{name}: {len(m)} ticks, r15 has {len(a15['tick_to_frame'])}")
    if m[0] != a15["tick_to_frame"][0] and not a.get("loop") and not name.endswith("_recover"):  # a recover opens on the strike's last drawing by design
        warns.append(f"{name}: opens on drawing {m[0]}, r15's clip opens on {a15['tick_to_frame'][0]} (the CHAIN skip compares them)")
    con = contract().get(name)  # R48 M: the Run 17 contract's key ticks win over the clip's own r16.starts
    keys = con["starts"] if con is not None else r16.get("starts", [])
    for s in keys:
        if 0 < int(s) < len(m) and m[int(s)] == m[int(s) - 1]:
            fails.append(f"{name}: no new drawing on the {'contract' if con is not None else 'clip'}'s key tick {s}")
    if con is not None and con["hold"] and hold and hold != con["hold"]:
        fails.append(f"{name}: r16.hold {hold} is not the contract's hold range {con['hold']}")
    # meter, two tempos
    hcut = max(1, (hold[1] - hold[0]) // 2) if hold else 0
    cut_hold = [hold[0], hold[0] + max(1, (hold[1] - hold[0]) - hcut)] if hold else []
    for tempo, mm, hh in (("1x", m, hold), ("cut", cut_map(m, hold, hcut), cut_hold)):
        if tempo == "cut" and not hold:
            cells.append("-")
            continue
        res: list[str] = []
        for label, ticks, kind in parts(mm, hh):
            kk = "idle" if kind_idle else kind
            r = meter(sh, f"{name}.{label}@{tempo}", ticks, kk, rot)
            if r is None:
                continue
            res.append(f"{label}:{fmt(r)}")
            if r["result"] != "PASS":
                fails.append(f"{name} {label}@{tempo}: {','.join(r['fails'])} (d/s {r['dps']}, hold {r['max_hold']}, pop {r['pop']})")
        cells.append(" | ".join(res) if res else "-")
    # ext loop
    ext = [int(v) for v in a.get("ext", [])]
    if ext:
        r = meter(sh, f"{name}.ext", ext, "idle", rot)
        cells.append("ext:" + fmt(r))
        if r is not None and r["result"] != "PASS":
            fails.append(f"{name} ext: {','.join(r['fails'])}")
        if ext[0] != m[-1] or ext[-1] != m[-1]:
            fails.append(f"{name}: the ext loop starts on {ext[0]} and ends on {ext[-1]}, the clip ends on {m[-1]}")
    else:
        cells.append("")
    # sockets + glow on extension drawings
    new_idx = sorted(i for i in set(m) | set(ext) if i >= sh.base)
    end_glow = [int((sh.cell(i, True)[..., 3] > 0).sum()) for i in (m[0], m[-1])]
    ref = min(end_glow)
    bad_s = 0
    bad_g = 0
    for i in new_idx:
        c = sh.cell(i)
        for sname, lim in SOCKET_LIMIT.items():
            if lim is None:
                continue
            p = sh.sockets(i).get(sname)
            if p is None:
                bad_s += 1
                fails.append(f"{name}: drawing {i} has no socket {sname}")
                continue
            _, d = snap_to_body(c, int(p[0]), int(p[1]))
            if d > lim:
                bad_s += 1
                fails.append(f"{name}: drawing {i} socket {sname} {p} is {d} px off the silhouette (limit {lim})")
        g = int((sh.cell(i, True)[..., 3] > 0).sum())
        if ref >= 4 and g < max(1, ref // 2):
            bad_g += 1
            fails.append(f"{name}: drawing {i} has {g} glow pixels, its pinned ends {end_glow}")
    cells.append(f"{len(new_idx)} new, sockets {'OK' if not bad_s else str(bad_s) + ' bad'}, glow {'OK' if not bad_g else str(bad_g) + ' bad'}")
    return cells


def as_played(sh: Sheets, tm: dict, off: dict | None, phases_clips: set[str], rot: bool, fails: list[str], warns: list[str]) -> list[str]:
    lines = ["", "### As played (the game's own tick maps, rows ON)", "",
             "| move/tempo | ticks | d/s (OFF) | longest hold (OFF) | census | pop (OFF) | contact |", "|---|---|---|---|---|---|---|"]
    for key, row in sorted(tm["rows"].items()):
        mp = [int(v) for v in row["map"]]
        if not any(i >= sh.base for i in mp):
            continue
        dps, hold, ok = judge(key.split("/")[0], mp)
        rr = meter(sh, key, mp, "idle" if is_idle(key.split("/")[0]) else "motion", rot)
        offrow = (off or {}).get("rows", {}).get(key)
        o_dps = o_hold = ""
        o_pop = ""
        if offrow:
            od, oh, _ = judge(key.split("/")[0], [int(v) for v in offrow["map"]])
            o_dps, o_hold = f" ({od:.1f})", f" ({oh})"
            orr = meter(sh, key + "@off", [int(v) for v in offrow["map"]], "idle" if is_idle(key.split("/")[0]) else "motion", rot)
            o_pop = f" ({orr['pop']})" if orr else ""
        contact = []
        for rc in row.get("rects", []):
            rect = rc["rect"]
            rx, ry, rw, rh = rect
            for t in range(int(rc["from"]), min(int(rc["to"]), len(mp))):
                bb = sh.bbox(mp[t])
                if bb is None:
                    contact.append(f"t{t}: empty")
                    continue
                gx, gy, gw, gh = bb[0] - 2, bb[1] - 2, bb[2] + 4, bb[3] + 4
                if not (gx <= rx and gy <= ry and gx + gw >= rx + rw and gy + gh >= ry + rh):
                    contact.append(f"t{t}: drawing {mp[t]} box {bb} does not enclose hitbox {rect}")
        ext_contact = any(mp[t] >= sh.base for rc in row.get("rects", []) for t in range(int(rc["from"]), min(int(rc["to"]), len(mp))))
        for c in sorted(set(contact))[:3]:
            # a contact drawing that is r15's own is baseline (the same row OFF fails identically): a warning; one of the extension's is a fail
            (fails if ext_contact else warns).append(("" if ext_contact else "BASELINE ") + f"{key}: contact {c}" + ("" if ext_contact else " (r15's own drawing, the same with the rows OFF)"))
        lines.append(f"| {key} | {len(mp)} | {dps:.1f}{o_dps} | {hold}{o_hold} | {'PASS' if ok else 'FAIL'} | {rr['pop'] if rr else 0}{o_pop} | {'OK' if not contact else str(len(set(contact))) + ' bad'} |")
        if not ok:
            ok_off = True
            worse = True
            if offrow:
                od2, oh2, ok_off = judge(key.split("/")[0], [int(v) for v in offrow["map"]])
                worse = dps < od2 - 0.05 or hold > oh2
            msg = f"{key}: as played d/s {dps:.1f}, longest hold {hold} (census bar; OFF {'passes' if ok_off else 'fails the same bar'})"
            if offrow and not ok_off and not worse:
                warns.append("BASELINE " + msg + ": no worse than OFF (an r15 part of the move)")
            else:
                fails.append(msg)
        if rr and rr["pop"]:
            warns.append(f"{key}: {rr['pop']} pop(s) over the whole move ({'; '.join(rr['pop_why'][:3])})")
    return lines


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[1:] if a.startswith("--") and "=" not in a}
    ext_dir = Path(args.get("ext", str(ROOT / "assets/bosses/desire_r47")))
    sub = set_mode(args.get("mode", "look"))
    if sub is not None:
        ext_dir = ext_dir / sub
    if not (ext_dir / f"{STEM}.json").exists():
        print(f"clip_check: no {ext_dir / (STEM + '.json')} (run tools/r47f/extend_atlas.py build)")
        return 2
    sh = Sheets(ext_dir)
    phases = args.get("phases", "true" if sub is not None else "hall,cloister,fall").split(",")
    only = set(args["clips"].split(",")) if args.get("clips") else None
    rot = "--rot" in flags
    fails: list[str] = []
    warns: list[str] = []
    lines = ["| clip | phase | tempo 1x | faster tempo (hold cut by half) | ext loop | new drawings |", "|---|---|---|---|---|---|"]
    names: set[str] = set()
    for ph in phases:
        for name in sh.ext["phases"].get(ph, []):
            if only and name not in only:
                continue
            names.add(name)
            cells = check_clip(sh, name, sh.ext["animations"][name], rot, fails, warns)
            lines.append(f"| {name} | {ph} | " + " | ".join(cells) + " |")
    if args.get("tickmaps"):
        tm = json.loads(Path(args["tickmaps"]).read_text(encoding="utf-8"))
        off = json.loads(Path(args["off"]).read_text(encoding="utf-8")) if args.get("off") else None
        lines += as_played(sh, tm, off, names, rot, fails, warns)
    verdict = "GREEN" if not fails else "RED"
    lines += ["", f"CLIP CHECK {verdict}: {len(names)} clips, {len(fails)} fails, {len(warns)} warnings"]
    lines += ["- FAIL " + f for f in fails] + ["- warn " + w for w in warns]
    text = "\n".join(lines) + "\n"
    if "md" in args:
        Path(args["md"]).parent.mkdir(parents=True, exist_ok=True)
        Path(args["md"]).write_text(text, encoding="utf-8", newline="\n")
    print(text)
    return 0 if verdict == "GREEN" else 1


if __name__ == "__main__":
    sys.exit(main())

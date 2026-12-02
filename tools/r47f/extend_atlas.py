"""Run 47 lane F: the atlas extension builder. A's and M's segment folders -> assets/bosses/desire_r47/ (body sheet, glow sheet, baked outline-flash
sheet, one JSON) that APPENDS frames after r15's 910 (new atlas indices), their sockets, `animations[clip]` with tick_to_frame and the r16 keys.
DesireVisual (game/bosses/desire_visual.gd, R47 hunk) merges it into meta() per phase when F2 DESIRE > R47 FLUID HALL / CLOISTER / FALL is ON.

  python tools/r47f/extend_atlas.py check [--src=DIR]
  python tools/r47f/extend_atlas.py build [--src=DIR] [--out=DIR]      (writes desire_r47.png / _glow.png / _flash.png / .json into --out)

The lead runs `build` on main after each merge and commits the four files; A and M never commit them (docs/goal47/ITER_F.md).

INPUT (assets/bosses/desire_r47/src/<hall|cloister|fall|true>/):
  <seg_id>/frames.png  strip of N NEW cells 160x128 (anchor [79, 122], +x), alpha 0/255, left to right, pinned ends excluded
  <seg_id>/glow.png    same size; the halo / eye / crack pixels only, copies of the body's opaque pixels (r15's glow sheet has exactly two colours)
  <seg_id>/seg.json    {"id","clip","form","cell","anchor","n","pin_first","pin_last","sequence":[{"ref":idx}|{"new":k}],"holds":[ticks per entry],
                        "hold_range":[a,b)|null (sequence positions),"sockets":[per NEW frame {feet,hand_r,palm,wrist_r,hand_l,head,halo,chest,pelvis}],
                        "kind":"motion"|"idle","source":{..}}
  <clip>.clip.json     {"clip","form","ticks","loop","kind","segments":[seg ids in order] ([] with an "ext" = r15's own tick map + the loop),"r16":{"starts","hold","contact"} (optional),
                        "ext": "<seg_id>" (optional: an idle LOOP segment that starts and ends on the clip's last drawing, [{"ref":i}|{"last":true}] at both ends;
                        its ticks are not counted in `ticks`; written as animations[clip].ext = per-tick atlas indices; the game cycles it wherever a move outlasts the clip)}
RULES: the clip's ticks = the sum of every hold = the r15 clip's own `ticks` (timing never changes); a shared pinned key pose at a join (seg k's last
entry = seg k+1's first) merges into ONE entry, ticks summed; new indices are assigned deterministically (phase order, clip, seg, k) and identical
pixels dedupe by hash; r16 defaults: hold = hold_range in ticks, starts = each segment's start tick (+ the hold's), contact = the r15 clip's own.
Exit code 0 = no errors (warnings are printed), 1 = errors.
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets/bosses/desire_r15"
OUT = ROOT / "assets/bosses/desire_r47"
SRC = OUT / "src"
FORMS = ROOT / "data/bosses/desire_forms.json"
SOCKETS9 = ["feet", "hand_r", "palm", "wrist_r", "hand_l", "head", "halo", "chest", "pelvis"]
# two atlases: the look C sheet the Hall, the Cloister and the Fall play (assets/bosses/desire_r15, cell 160x128) and the TRUE FORM's (assets/bosses/desire_true, cell 176x168,
# anchor [73, 156]: the end of the Fall). Each gets its own extension (indices appended after its own frames, its own four files).
MODES = {
    "look": {"base": ROOT / "assets/bosses/desire_r15", "phases": ["hall", "cloister", "fall"], "cell": (160, 128), "anchor": (79, 122), "cols": 16, "sockets": SOCKETS9, "sub": "", "stem": "desire_r47"},
    "true": {"base": ROOT / "assets/bosses/desire_true", "phases": ["true"], "cell": (176, 168), "anchor": (73, 156), "cols": 8, "sockets": SOCKETS9 + ["cradle"], "sub": "true", "stem": "desire_r47_true"},
}
PHASES = MODES["look"]["phases"]
CELL = MODES["look"]["cell"]
ANCHOR = MODES["look"]["anchor"]
COLS = MODES["look"]["cols"]
SOCKETS = MODES["look"]["sockets"]
SUB = ""
STEM = "desire_r47"


def set_mode(mode: str) -> None:
    """Rebind the atlas constants (the script is single-threaded: one mode at a time)."""
    global R15, PHASES, CELL, ANCHOR, COLS, SOCKETS, SUB, STEM
    m = MODES[mode]
    R15, PHASES, CELL, ANCHOR, COLS, SOCKETS, SUB, STEM = m["base"], m["phases"], m["cell"], m["anchor"], m["cols"], m["sockets"], m["sub"], m["stem"]


FLASH = (0xF8, 0xF2, 0xE0, 255)
# how far a socket may sit from the nearest opaque pixel (px), calibrated on r15's own 861 drawings (hand_r/palm 99 % ON a pixel, chest 93 %,
# pelvis p90 1, wrist_r p90 2, head/hand_l p90 3, halo p50 1.4 p90 2: the ring floats; feet is the anchor and sits on the ground line, never a pixel)
SOCKET_LIMIT = {"hand_r": 1, "palm": 1, "chest": 2, "pelvis": 3, "wrist_r": 3, "head": 4, "hand_l": 4, "halo": 4, "feet": None}
SNAP_SOCKETS = {"hand_r", "palm", "chest"}  # snapped onto the body when within SNAP_PX (the ride and the hit read them as body points)
SNAP_PX = 3

errors: list[str] = []
warnings: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def warn(msg: str) -> None:
    warnings.append(msg)


def load_json(p: Path) -> dict:
    return json.loads(p.read_text(encoding="utf-8-sig"))


class Seg:
    def __init__(self, phase: str, folder: Path):
        self.phase = phase
        self.folder = folder
        self.ok = False
        j = load_json(folder / "seg.json")
        self.j = j
        self.id = str(j.get("id", folder.name))
        if self.id != folder.name:
            warn(f"{phase}/{folder.name}: seg.json id '{self.id}' differs from the folder name (the folder name is used)")
            self.id = folder.name
        self.clip = str(j.get("clip", ""))
        self.n = int(j.get("n", 0))
        self.sequence: list[dict] = j.get("sequence", [])
        self.holds: list[int] = [int(h) for h in j.get("holds", [])]
        self.hold_range = j.get("hold_range")
        self.kind = j.get("kind", "motion")
        self.cells: list[np.ndarray] = []
        self.glows: list[np.ndarray] = []
        self.sockets: list[dict] = j.get("sockets", [])

    def label(self) -> str:
        return f"{self.phase}/{self.id}"

    def load_and_check(self, r15_names_len: int) -> bool:
        L = self.label()
        j = self.j
        n0 = len(errors)
        if list(j.get("cell", list(CELL))) != list(CELL):
            err(f"{L}: cell {j.get('cell')} is not {list(CELL)}")
        if list(j.get("anchor", list(ANCHOR))) != list(ANCHOR):
            err(f"{L}: anchor {j.get('anchor')} is not {list(ANCHOR)}")
        if not self.clip:
            err(f"{L}: seg.json has no clip")
        if len(self.sequence) != len(self.holds):
            err(f"{L}: {len(self.sequence)} sequence entries but {len(self.holds)} holds")
        if any(h < 1 for h in self.holds):
            err(f"{L}: a hold under 1 tick")
        used: set[int] = set()
        for i, e in enumerate(self.sequence):
            if "ref" in e:
                if not 0 <= int(e["ref"]) < r15_names_len:
                    err(f"{L}: sequence[{i}] ref {e['ref']} is not an r15 atlas index (0..{r15_names_len - 1})")
            elif "new" in e:
                k = int(e["new"])
                used.add(k)
                if not 0 <= k < self.n:
                    err(f"{L}: sequence[{i}] new {k} outside 0..{self.n - 1}")
            elif e.get("last") is True:
                pass  # the clip's last drawing (an ext loop's pinned end)
            else:
                err(f"{L}: sequence[{i}] is neither ref, new nor last")
        for k in range(self.n):
            if k not in used:
                warn(f"{L}: new drawing {k} is never in the sequence")
        if self.sequence and "ref" in self.sequence[0] and j.get("pin_first") is not None and int(j["pin_first"]) != int(self.sequence[0]["ref"]):
            err(f"{L}: pin_first {j['pin_first']} is not the first sequence entry {self.sequence[0]}")
        if self.sequence and "ref" in self.sequence[-1] and j.get("pin_last") is not None and int(j["pin_last"]) != int(self.sequence[-1]["ref"]):
            err(f"{L}: pin_last {j['pin_last']} is not the last sequence entry {self.sequence[-1]}")
        hr = self.hold_range
        if hr is not None and not (isinstance(hr, list) and len(hr) == 2 and 0 <= int(hr[0]) < int(hr[1]) <= len(self.sequence)):
            err(f"{L}: hold_range {hr} is not [a, b) inside 0..{len(self.sequence)}")
        # pictures
        for name, store in (("frames.png", self.cells), ("glow.png", self.glows)):
            p = self.folder / name
            if self.n == 0 and not p.exists():
                continue
            if not p.exists():
                err(f"{L}: {name} missing")
                continue
            im = Image.open(p).convert("RGBA")
            a = np.array(im)
            if a.shape[0] != CELL[1] or a.shape[1] != CELL[0] * self.n:
                err(f"{L}: {name} is {a.shape[1]}x{a.shape[0]}, expected {CELL[0] * self.n}x{CELL[1]} ({self.n} cells)")
                continue
            al = a[..., 3]
            if not np.isin(al, (0, 255)).all():
                err(f"{L}: {name} has alpha other than 0/255 ({int((~np.isin(al, (0, 255))).sum())} pixels)")
            for k in range(self.n):
                store.append(a[:, k * CELL[0]:(k + 1) * CELL[0]].copy())
        if len(self.cells) == self.n and len(self.glows) == self.n:
            for k in range(self.n):
                c, g = self.cells[k], self.glows[k]
                if c[..., 3].sum() == 0:
                    err(f"{L}: new drawing {k} is empty")
                ga = g[..., 3] > 0
                bad = ga & ((c[..., 3] == 0) | (c[..., :3] != g[..., :3]).any(-1))
                if bad.any():
                    err(f"{L}: glow of drawing {k}: {int(bad.sum())} pixels are not opaque body pixels of the same colour")
        # sockets
        if len(self.sockets) != self.n:
            err(f"{L}: {len(self.sockets)} socket entries for {self.n} new drawings")
        else:
            for k, sk in enumerate(self.sockets):
                for s in SOCKETS:
                    if s not in sk:
                        err(f"{L}: drawing {k} has no socket '{s}'")
                        continue
                    x, y = int(sk[s][0]), int(sk[s][1])
                    if not (0 <= x < CELL[0] and 0 <= y < CELL[1]):
                        err(f"{L}: drawing {k} socket {s} {sk[s]} is outside the cell")
        self.ok = len(errors) == n0
        return self.ok


def snap_to_body(cell: np.ndarray, x: int, y: int) -> tuple[list[int], int]:
    """Nearest opaque pixel to (x, y); returns ([x, y], distance in px)."""
    m = cell[..., 3] > 0
    if 0 <= y < m.shape[0] and 0 <= x < m.shape[1] and m[y, x]:
        return [x, y], 0
    ys, xs = np.where(m)
    if not len(xs):
        return [x, y], 999
    i = int(((xs - x) ** 2 + (ys - y) ** 2).argmin())
    return [int(xs[i]), int(ys[i])], int(round(((xs[i] - x) ** 2 + (ys[i] - y) ** 2) ** 0.5))


def outline_flash(img: np.ndarray) -> np.ndarray:
    """The game's DesireVisual.outline_flash, baked: an opaque pixel with a transparent 4-neighbour (or on the sheet's edge) turns warm white."""
    a = img[..., 3] > 127
    pad = np.pad(a, 1, constant_values=False)
    nb = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    edge = a & ~nb
    out = img.copy()
    out[edge] = FLASH
    return out


def collect(src: Path) -> tuple[list[tuple[str, dict, list[Seg], "Seg | None"]], dict]:
    """[(phase, clip.json dict, [Seg...])] in deterministic order."""
    r15 = load_json(R15 / "desire.json")
    n15 = len(r15["frame_names"])
    clips: list[tuple[str, dict, list[Seg], Seg | None]] = []
    seen_clip: dict[str, str] = {}
    for phase in PHASES:
        pdir = src / phase
        if not pdir.is_dir():
            continue
        for cf in sorted(pdir.glob("*.clip.json")):
            cj = load_json(cf)
            name = str(cj.get("clip", cf.name[: -len(".clip.json")]))
            if name in seen_clip:
                err(f"{phase}/{cf.name}: clip {name} also in {seen_clip[name]}")
                continue
            seen_clip[name] = phase
            segs: list[Seg] = []
            for sid in cj.get("segments", []):
                sf = pdir / str(sid)
                if not (sf / "seg.json").exists():
                    err(f"{phase}/{cf.name}: segment folder {sid} has no seg.json")
                    continue
                s = Seg(phase, sf)
                if s.clip and s.clip != name:
                    err(f"{s.label()}: seg.json clip '{s.clip}' is in {cf.name} ({name})")
                s.load_and_check(n15)
                segs.append(s)
            if not segs and not cj.get("ext"):
                err(f"{phase}/{cf.name}: no segments (and no ext loop: nothing to add)")
            ext_seg: Seg | None = None
            if cj.get("ext"):
                ef = pdir / str(cj["ext"])
                if not (ef / "seg.json").exists():
                    err(f"{phase}/{cf.name}: ext segment folder {cj['ext']} has no seg.json")
                else:
                    ext_seg = Seg(phase, ef)
                    ext_seg.load_and_check(n15)
                    if ext_seg.clip and ext_seg.clip != name:
                        err(f"{ext_seg.label()}: seg.json clip '{ext_seg.clip}' is the ext loop of {name}")
            clips.append((phase, cj, segs, ext_seg))
    # a segment folder that no clip file names
    named = {s.id for _, _, ss, _ in clips for s in ss} | {e.id for _, _, _, e in clips if e is not None}
    for phase in PHASES:
        pdir = src / phase
        if pdir.is_dir():
            for d in sorted(pdir.iterdir()):
                if d.is_dir() and (d / "seg.json").exists() and d.name not in named:
                    warn(f"{phase}/{d.name}: a segment no .clip.json names (ignored)")
    return clips, r15


def build(src: Path, out: Path | None) -> int:
    clips, r15 = collect(src)
    names15: list[str] = r15["frame_names"]
    n15 = len(names15)
    anims15: dict = r15["animations"]
    sockets15: dict = r15["sockets"]
    forms = load_json(FORMS).get("forms", {}) if FORMS.exists() else {}

    # ---- the atlas: unique cells in deterministic order
    uniq: dict[str, int] = {}  # hash -> new index (0-based, add n15 for the atlas index)
    new_cells: list[np.ndarray] = []
    new_glows: list[np.ndarray] = []
    new_names: list[str] = []
    new_sockets: list[dict] = []
    new_clipform: list[set] = []  # forms of the clips that use each new drawing
    src_of: list[str] = []
    animations: dict[str, dict] = {}
    clip_phase: dict[str, str] = {}
    stats: list[str] = []

    for phase, cj, segs, ext_seg in clips:
        name = str(cj.get("clip"))
        form = str(cj.get("form", segs[0].j.get("form", "") if segs else ""))
        want = forms.get(name)
        if want is not None and form and form != want:
            warn(f"{phase}/{name}: form '{form}' differs from data/bosses/desire_forms.json '{want}'")
        if name not in anims15:
            err(f"{phase}/{name}: no clip of this name in r15's desire.json (timing never changes: a new clip has no contract)")
            continue
        if any(not s.ok for s in segs) or (ext_seg is not None and not ext_seg.ok):
            err(f"{phase}/{name}: a segment failed its checks, clip skipped")
            continue
        a15 = anims15[name]
        # entries: (key, ticks); key = ("r15", idx) | ("new", seg_id, k)
        entries: list[list] = []
        seg_start: dict[str, int] = {}
        hold_ticks: list[tuple[int, int, str]] = []
        t = 0
        if not segs:  # an ext-only clip: r15's own tick map + the loop (the clip passes already, it is only outlasted)
            for v in a15["tick_to_frame"]:
                if entries and entries[-1][0] == ("r15", int(v)):
                    entries[-1][1] += 1
                else:
                    entries.append([("r15", int(v)), 1])
            t = len(a15["tick_to_frame"])
        for s in segs:
            seg_start[s.id] = t
            if s.hold_range is not None:
                a, b = int(s.hold_range[0]), int(s.hold_range[1])
                hold_ticks.append((t + sum(s.holds[:a]), t + sum(s.holds[:b]), s.id))
            for e, h in zip(s.sequence, s.holds):
                if e.get("last") is True:
                    err(f"{s.label()}: {{\"last\": true}} is only for an ext loop's pinned ends")
                    continue
                key = ("r15", int(e["ref"])) if "ref" in e else ("new", s.id, int(e["new"]))
                if entries and entries[-1][0] == key:
                    entries[-1][1] += h
                else:
                    entries.append([key, h])
            t += sum(s.holds)
        total = t
        if "ticks" in cj and int(cj["ticks"]) != total:
            err(f"{phase}/{name}: clip.json says {cj['ticks']} ticks, the segments hold {total}")
        if total != int(a15["ticks"]):
            err(f"{phase}/{name}: the segments hold {total} ticks, the r15 clip has {a15['ticks']} (timing never changes)")
            continue
        by_id = {s.id: s for s in segs}
        if ext_seg is not None:
            by_id[ext_seg.id] = ext_seg

        def idx_of(key: tuple) -> int:
            if key[0] == "r15":
                return int(key[1])
            s = by_id[key[1]]
            k = key[2]
            cell, glow = s.cells[k], s.glows[k]
            hsh = hashlib.sha1(cell.tobytes() + b"|" + glow.tobytes()).hexdigest()
            if True:
                if hsh in uniq:
                    idx = n15 + uniq[hsh]
                    if abs(np.array(new_sockets[uniq[hsh]]["hand_r"]) - np.array(s.sockets[k]["hand_r"])).max() > 2:
                        warn(f"{s.label()}: drawing {k} duplicates {new_names[uniq[hsh]]} but its hand_r socket differs (the first one is kept)")
                    new_clipform[uniq[hsh]].add(form)
                else:
                    uniq[hsh] = len(new_cells)
                    idx = n15 + len(new_cells)
                    sk: dict[str, list[int]] = {}
                    for sname in SOCKETS:
                        x, y = int(s.sockets[k][sname][0]), int(s.sockets[k][sname][1])
                        p, d = snap_to_body(cell, x, y)
                        lim = SOCKET_LIMIT.get(sname)
                        if sname in SNAP_SOCKETS and d <= SNAP_PX:
                            pass  # snapped onto the body
                        else:
                            if lim is not None and d > lim:
                                warn(f"{s.label()}: drawing {k} socket {sname} {[x, y]} is {d} px off the silhouette (limit {lim}; kept as given)")
                            p = [x, y]
                        sk[sname] = p
                    if "cradle" in s.sockets[k]:
                        sk["cradle"] = [int(s.sockets[k]["cradle"][0]), int(s.sockets[k]["cradle"][1])]
                    new_cells.append(cell)
                    new_glows.append(glow)
                    new_names.append(f"r47_{s.id}_{k}")
                    new_sockets.append(sk)
                    new_clipform.append({form})
                    src_of.append(f"{s.label()}#{k}")
                return idx

        t2f: list[int] = []
        first_seen = None
        for key, h in entries:
            idx = idx_of(key)
            t2f.extend([idx] * h)
            if first_seen is None:
                first_seen = idx
        # the ext loop: starts and ends on the clip's last drawing
        ext_t2f: list[int] = []
        if ext_seg is not None:
            last_key = entries[-1][0]
            keys: list[tuple] = []
            for i, e in enumerate(ext_seg.sequence):
                if e.get("last") is True:
                    keys.append(last_key)
                elif "ref" in e:
                    keys.append(("r15", int(e["ref"])))
                else:
                    keys.append(("new", ext_seg.id, int(e["new"])))
            if len(keys) < 4:
                err(f"{phase}/{name}: the ext loop has {len(keys)} entries (a loop needs a start, a body and an end)")
            else:
                idx_last = idx_of(last_key)
                if idx_of(keys[0]) != idx_last or idx_of(keys[-1]) != idx_last:
                    err(f"{ext_seg.label()}: the loop must start and end on the clip's last drawing ({idx_last}); it starts on {idx_of(keys[0])} and ends on {idx_of(keys[-1])}")
                for key, h in zip(keys, ext_seg.holds):
                    ext_t2f.extend([idx_of(key)] * h)
                if not 12 <= len(ext_t2f) <= 90:
                    warn(f"{ext_seg.label()}: the ext loop is {len(ext_t2f)} ticks (20-40 is the brief)")
        # r16 keys: explicit (clip.json) > derived; contact falls back to the r15 clip's own
        r16: dict = {}
        r15_r16 = a15.get("r16", {}) or {}
        if hold_ticks:
            hold_ticks.sort(key=lambda x: -(x[1] - x[0]))
            if len(hold_ticks) > 1:
                warn(f"{phase}/{name}: {len(hold_ticks)} segments name a hold_range; the longest ({hold_ticks[0][2]}) is r16.hold")
            r16["hold"] = [hold_ticks[0][0], hold_ticks[0][1]]
        elif r15_r16.get("hold"):
            r16["hold"] = list(r15_r16["hold"])
        starts = sorted({seg_start[s.id] for s in segs} | ({r16["hold"][0]} if "hold" in r16 else set()))
        if not segs:
            starts = list(r15_r16.get("starts", [0]))
        r16["starts"] = starts
        if r15_r16.get("contact"):
            r16["contact"] = list(r15_r16["contact"])
        for k, v in (cj.get("r16") or {}).items():
            r16[k] = v  # explicit keys win
        if "hold" in r16 and not (0 <= int(r16["hold"][0]) < int(r16["hold"][1]) <= total):
            err(f"{phase}/{name}: r16.hold {r16['hold']} is not inside 0..{total}")
        if "contact" in r16 and not (0 <= int(r16["contact"][0]) < int(r16["contact"][1]) <= total):
            err(f"{phase}/{name}: r16.contact {r16['contact']} is not inside 0..{total}")
        loop15 = bool(a15.get("loop", False))
        loop_now = bool(cj["loop"]) if "loop" in cj else loop15
        if loop_now != loop15:
            if loop15 and not loop_now and ext_t2f:
                # an r15 loop the move outlasts: it plays once, then the ext loop turns (no wrap-around back to its first drawings in the middle of a tell)
                warn(f"{phase}/{name}: loop false over r15's loop true (its ext loop turns when the move outlasts the clip)")
            else:
                err(f"{phase}/{name}: loop {cj['loop']} differs from the r15 clip ({a15.get('loop')}); only an r15 loop with an ext loop may say false")
        distinct = sorted(set(t2f))
        animations[name] = {
            "first": int(first_seen if first_seen is not None else 0),
            "count": len(distinct),
            "tick_to_frame": t2f,
            "loop": loop_now,
            "ticks": total,
            "source": f"R47 (tools/r47f/extend_atlas.py): {phase} family, segments {[s.id for s in segs]}",
            "r16": r16,
            "kind": str(cj.get("kind", segs[0].kind if segs else "motion")),
            "r47": True,  # the game fits these clips to a move's ticks by the hold-range / ext-loop rule (DesireVisual.r47_fit), never a held drawing or a squeeze
        }
        if ext_t2f:
            animations[name]["ext"] = ext_t2f
        clip_phase[name] = phase
        stats.append(f"  {phase:9s} {name:22s} {total:3d} ticks, {len(entries):3d} entries, {len(distinct):3d} drawings")

    if errors:
        return finish(1, stats, 0)
    n = len(new_cells)
    sheet_w = COLS * CELL[0]
    rows = max(1, (n + COLS - 1) // COLS)
    sheet_h = rows * CELL[1]
    if n:
        body = np.zeros((sheet_h, sheet_w, 4), np.uint8)
        glow = np.zeros_like(body)
        frames = []
        for i, (c, g) in enumerate(zip(new_cells, new_glows)):
            x, y = (i % COLS) * CELL[0], (i // COLS) * CELL[1]
            body[y:y + CELL[1], x:x + CELL[0]] = c
            glow[y:y + CELL[1], x:x + CELL[0]] = g
            frames.append({"filename": new_names[i], "frame": {"x": x, "y": y, "w": CELL[0], "h": CELL[1]}})
        flash = outline_flash(body)
    # tall_only: a new drawing only tall-form clips use (the form lock refuses it once the transformation has unfolded)
    tall_only = [n15 + i for i in range(n) if new_clipform[i] and new_clipform[i] <= {"tall"}]
    meta = {
        "schema": "r47-ext-1",
        "source": "tools/r47f/extend_atlas.py",
        "base": n15,
        "cell": list(CELL),
        "anchor": list(ANCHOR),
        "atlas_cols": COLS,
        "sheet": [sheet_w, sheet_h] if n else [0, 0],
        "frame_names": new_names,
        "frames": frames if n else [],
        "sockets": {new_names[i]: new_sockets[i] for i in range(n)},
        "tall_only": tall_only,
        "animations": animations,
        "phases": {ph: sorted(c for c, p in clip_phase.items() if p == ph) for ph in PHASES},
        "provenance": src_of,
    }
    if out is not None:
        out = out / SUB if SUB else out
        out.mkdir(parents=True, exist_ok=True)
        (out / f"{STEM}.json").write_text(json.dumps(meta, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        if n:
            Image.fromarray(body, "RGBA").save(out / f"{STEM}.png", optimize=True)
            Image.fromarray(glow, "RGBA").save(out / f"{STEM}_glow.png", optimize=True)
            Image.fromarray(flash, "RGBA").save(out / f"{STEM}_flash.png", optimize=True)
        else:
            for f in (f"{STEM}.png", f"{STEM}_glow.png", f"{STEM}_flash.png"):
                (out / f).unlink(missing_ok=True)
    return finish(0, stats, n)


def finish(code: int, stats: list[str], n: int) -> int:
    for s in stats:
        print(s)
    for w in warnings:
        print("WARN", w)
    for e in errors:
        print("ERROR", e)
    print(f"extend_atlas: {'RED' if errors else 'GREEN'}: {len(stats)} clips, {n} new drawings, {len(warnings)} warnings, {len(errors)} errors")
    return 1 if errors else code


def main(argv: list[str]) -> int:
    if not argv or argv[0] not in ("check", "build"):
        print(__doc__)
        return 2
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    src = Path(args.get("src", str(SRC)))
    out = Path(args.get("out", str(OUT))) if argv[0] == "build" else None
    code = 0
    for mode in ("look", "true"):
        if mode == "true" and not any((src / "true").glob("*.clip.json")):
            if out is not None:  # no true-form clips: no stale true extension either
                for f in (MODES["true"]["stem"] + ".png", MODES["true"]["stem"] + "_glow.png", MODES["true"]["stem"] + "_flash.png", MODES["true"]["stem"] + ".json"):
                    (out / "true" / f).unlink(missing_ok=True)
            continue
        errors.clear()
        warnings.clear()
        set_mode(mode)
        print(f"== {mode} atlas ({MODES[mode]['base'].name}, cell {MODES[mode]['cell'][0]}x{MODES[mode]['cell'][1]})")
        code |= build(src, out)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

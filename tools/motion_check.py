#!/usr/bin/env python3
"""motion_check: red/green numbers for animations (night 01 doc, section 12.1).

Vision models cannot judge motion, so every move is measured. For each move it prints a table row
with 11 checks, GREEN / RED / GREY ("no data", never green) / n/a (does not apply to this move):

  pops     silhouette IoU >= 0.6 and centre shift <= 6 px between consecutive drawings (strike/smear exempt)
  foot     a planted foot drifts <= 1 px against the ground at the move's speed
  swing    slash: tip sweeps >= 100 deg in the declared direction; thrust: >= 12 px straight; the tip
           moves BACKWARD during the wind-up
  grip     hand_r within 2 px of the grip every drawing (daggers: both hands; bow: hand_l on grip,
           hand_r at the string while drawing)
  fx       pixelfx arc within 22.5 deg of the tip sweep at contact, covers the tip path; projectiles
           leave within 2 px of a hand/bow socket on the release drawing
  hitbox   active exactly on the strike drawings, covers >= 70% of the effect pixels, nothing behind the hero
  timing   strip ticks = AttackData total, strike drawing on the first active frame, act timing matches
  latency  (Bridge logs) jump/dash/attack show a change within 1 frame of the press, turnaround within 2
  judder   constant speed moves a whole number of pixels per frame (no 3-4-3-4)
  mirror   facing left mirrors every socket, hitbox and effect
  pixels   tools/pixel_lint.py passes on the strip

Usage:
  python tools/motion_check.py --sprite assets/approved/hero/hero_v1.json [--attacks data/attacks]
        [--anim run] [--bridge LOG.json ...] [--id hero_v1] [--tier ferrum_t1] [--speed run=240]
        [--no-images] [--strict] [-v]

Writes proofs/n1/<id>/motion_check.md and an onion-skin PNG per move (tools/move_proof.py).
Exit 0 = no RED (and, with --strict, no GREY), 1 otherwise.

Inputs: a sprite JSON, either schema 1 (docs/design/BAKE_RIG_PLAN.md section 8: per-animation strips,
drawings with sockets/tags) or the older flat hero_v1 format (one strip, frame_names, sockets keyed
"<anim>_<i>"). Drawing tags: strike | smear | contact | plant | windup | draw | hold | release.
AttackData .tres files are matched to animations by their sprite_anim (see game/combat/attack_data.gd).
Sockets are offsets from the anchor, x positive toward the facing, y down.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

GREEN, RED, GREY, NA = "GREEN", "RED", "GREY", "n/a"
CHECKS = ["pops", "foot", "swing", "grip", "fx", "hitbox", "timing", "latency", "judder", "mirror", "pixels"]
STRIKE_TAGS = {"strike", "smear", "contact"}

# thresholds straight from the night doc
POP_IOU, POP_SHIFT = 0.6, 6.0
FOOT_DRIFT = 1.0
SWEEP_DEG, THRUST_PX = 100.0, 12.0
WINDUP_BACK_DEG, WINDUP_BACK_PX = 10.0, 4.0
GRIP_PX = 2.0
FX_ANGLE_DEG, FX_ORIGIN_PX, FX_PATH_COVER = 22.5, 2.0, 0.8
FX_TICK_COVER = 0.8  # Day 01 review (C1 item 1): every active tick, the effect frame shown on it covers >= 80% of that tick's tip path
DASH_BEHIND_PX = 30.0  # a dash attack's rect may reach this far behind: the dash carried the hero past bodies before the cut was live
HIT_COVER = 0.7
BEHIND_TOL_PX = 4.0
HEAD_Y = -44  # Day 01: an overhead swing starts behind and ABOVE the head; a rect wholly above this line may reach behind
KNEE_Y = -26  # ... and a rising cut starts behind the heels: a rect wholly below this line (along the floor) may too


def fitted_arc(atk: dict[str, Any], entry: dict[str, Any] | None) -> bool:
    """Day 01: an arc drawn along this move's own blade path (one recipe per move, research_pixelfx.md 4): it spawns one sheet
    frame before the strike drawing so sheet frame 1 lands on it (AttackValidator uses the same rule). It has no angle variant."""
    if not entry:
        return False
    if atk.get("_arc_layer"):
        return True  # Run 05: the arc sheet is spawned at arc_f and the hit rects are its own pixels
    sf = int(atk.get("fx_spawn_f", -1))
    return sf >= 0 and sf + round(60 / float(entry.get("fps", 30))) == int(atk.get("startup_f", -99))
LATENCY_F, TURN_LATENCY_F = 1, 2
FX_OFFSET_OK_PX, FX_OFFSET_MAX_PX = 2.0, 16.0  # fx origin: on the socket, or up to 16 px with a written reason

# ---------------------------------------------------------------------------
# small value types
# ---------------------------------------------------------------------------


@dataclass
class Res:
    status: str = GREY
    msg: str = "no data"
    detail: list[str] = field(default_factory=list)

    @staticmethod
    def green(msg: str = "", detail: list[str] | None = None) -> "Res":
        return Res(GREEN, msg, detail or [])

    @staticmethod
    def red(msg: str, detail: list[str] | None = None) -> "Res":
        return Res(RED, msg, detail or [])

    @staticmethod
    def grey(msg: str = "no data") -> "Res":
        return Res(GREY, msg)

    @staticmethod
    def na(msg: str = "does not apply") -> "Res":
        return Res(NA, msg)


@dataclass
class Drawing:
    index: int
    img: np.ndarray  # HxWx4 cell, facing right
    sockets: dict[str, tuple[float, float]]  # offsets from the anchor, x toward the facing, y down
    tags: set[str] = field(default_factory=set)
    hold: int = 1
    weapon_front: bool = True

    def mask(self) -> np.ndarray:
        return self.img[..., 3] > 0


@dataclass
class Anim:
    name: str
    cell: tuple[int, int]
    anchor: tuple[float, float]
    drawings: list[Drawing]
    tick_to_frame: list[int]
    phases: dict[str, list[int]] = field(default_factory=dict)
    attack_id: str = ""
    loop: bool = False
    strip_path: Path | None = None
    weapon_strips: dict[str, list[np.ndarray]] = field(default_factory=dict)
    ticks_declared: int | None = None

    @property
    def ticks(self) -> int:
        return len(self.tick_to_frame)

    def sock(self, idx: int, name: str) -> tuple[float, float] | None:
        return self.drawings[idx].sockets.get(name)


@dataclass
class Move:
    name: str
    anim_name: str
    anim: Anim | None
    attack: dict[str, Any] | None
    results: dict[str, Res] = field(default_factory=dict)
    images: list[Path] = field(default_factory=list)

    def status(self) -> str:
        sts = [r.status for r in self.results.values()]
        if RED in sts:
            return RED
        if GREY in sts:
            return GREY
        return GREEN


# ---------------------------------------------------------------------------
# .tres (AttackData) reader
# ---------------------------------------------------------------------------


class _Tres:
    """Tiny recursive-descent reader for the value syntax Godot writes in .tres files."""

    def __init__(self, s: str):
        self.s, self.i = s, 0

    def ws(self) -> None:
        while self.i < len(self.s) and self.s[self.i] in " \t\r\n":
            self.i += 1

    def value(self) -> Any:
        self.ws()
        s = self.s
        c = s[self.i]
        if c == "&" and s[self.i + 1] == '"':
            self.i += 1
            return self.string()
        if c == '"':
            return self.string()
        if c == "[":
            return self.seq("[", "]")
        if c == "{":
            return self.dict_()
        m = re.compile(r"-?\d+(\.\d+)?([eE][-+]?\d+)?").match(s, self.i)
        if m and (c.isdigit() or c == "-"):
            self.i = m.end()
            txt = m.group(0)
            return float(txt) if ("." in txt or "e" in txt.lower()) else int(txt)
        m = re.compile(r"[A-Za-z_][A-Za-z_0-9]*").match(s, self.i)
        if not m:
            raise ValueError(f"bad value at {self.i}: {s[self.i:self.i + 20]!r}")
        word = m.group(0)
        self.i = m.end()
        if word in ("true", "false"):
            return word == "true"
        if word == "null":
            return None
        if word in ("inf", "nan"):
            return float(word)
        if s[self.i:self.i + 1] == "[":  # Array[Type]( ... )
            self.i = s.index("]", self.i) + 1
        self.ws()
        if s[self.i:self.i + 1] == "(":
            items = self.seq("(", ")")
            if word in ("ExtResource", "SubResource"):
                return f"{word}:{items[0] if items else ''}"
            if word == "Array":
                return items[0] if items and isinstance(items[0], list) else items
            return items
        return word

    def string(self) -> str:
        assert self.s[self.i] == '"'
        self.i += 1
        out = []
        while self.s[self.i] != '"':
            if self.s[self.i] == "\\":
                self.i += 1
            out.append(self.s[self.i])
            self.i += 1
        self.i += 1
        return "".join(out)

    def seq(self, open_: str, close: str) -> list[Any]:
        assert self.s[self.i] == open_
        self.i += 1
        items: list[Any] = []
        while True:
            self.ws()
            if self.s[self.i] == close:
                self.i += 1
                return items
            items.append(self.value())
            self.ws()
            if self.s[self.i] == ",":
                self.i += 1

    def dict_(self) -> dict[Any, Any]:
        self.i += 1
        out: dict[Any, Any] = {}
        while True:
            self.ws()
            if self.s[self.i] == "}":
                self.i += 1
                return out
            k = self.value()
            self.ws()
            self.i += 1  # ':'
            out[k] = self.value()
            self.ws()
            if self.s[self.i] == ",":
                self.i += 1


def parse_tres(path: Path) -> dict[str, Any]:
    """Return the [resource] properties of a .tres as plain Python values (Vector2 -> [x, y], Rect2 -> [x, y, w, h])."""
    text = Path(path).read_text(encoding="utf-8")
    out: dict[str, Any] = {}
    in_res = False
    lines = text.split("\n")
    i = 0
    while i < len(lines):
        line = lines[i]
        i += 1
        if line.startswith("["):
            in_res = line.strip() == "[resource]"
            continue
        if not in_res or "=" not in line:
            continue
        key, _, rest = line.partition("=")
        rest = rest.strip()
        while rest.count('"') % 2 == 1 and i < len(lines):  # multi-line string
            rest += "\n" + lines[i]
            i += 1
        try:
            out[key.strip()] = _Tres(rest).value()
        except (ValueError, IndexError, AssertionError):
            out[key.strip()] = rest
    return out


ATTACK_DEFAULTS: dict[str, Any] = {
    "id": "", "type": "ferrum", "situation": "ground", "input_kind": "attack",
    "startup_f": 6, "active_f": 3, "recovery_f": 14, "sprite_anim": "",
    "drawing_map": [], "hit_rects": [], "swing_kind": "none", "swing_dir": 1, "tip_socket": "weapon_tip",
    "grip_mode": "", "fx_id": "", "fx_socket": "weapon_tip", "fx_angle_deg": 0.0, "fx_offset": [0.0, 0.0], "fx_spawn_f": -1, "fx_lead_f": 0,
    "fx_windup_f": -1, "fx_hit_f": [], "fx_freeze_f": -1, "fx_recovery_f": -1, "arc_fx": "", "arc_f": -1,
    "release_f": -1, "projectile_socket": "", "move_mode": "free", "move_speed_px_s": 0.0,
    "move_from_f": 0, "move_to_f": 0, "move_blend_f": 4, "fx_offset_note": "", "cancel_from_f": -1, "next_id": "", "radial": False,
}


_ARC_CATALOG_PATH = ROOT / "data" / "fx_catalog_arcs.json"


def load_attack(path: Path) -> dict[str, Any]:
    d = dict(ATTACK_DEFAULTS)
    d.update(parse_tres(path))
    d["_path"] = str(path)
    # Run 05 (lane B): a move with an arc layer draws that sheet instead of its old fx_id (MoveRunner.arc_active) and its hit rects follow the arc's own
    # pixels (ArcRects), so every effect check reads the arc: its sheet, its spawn frame (arc_f, else the smear frame), the arc's act timing, no fitted offset.
    arc = str(d.get("arc_fx", ""))
    if arc and _ARC_CATALOG_PATH.exists():
        entry = json.loads(_ARC_CATALOG_PATH.read_text(encoding="utf-8")).get(arc)
        if entry:
            d["fx_id"] = arc
            d["_arc_layer"] = True
            af = int(d.get("arc_f", -1))
            d["fx_spawn_f"] = af if af >= 0 else max(0, int(d["startup_f"]) - 1)
            d["fx_offset"] = [0.0, 0.0]
            d["fx_offset_note"] = ""
            act = entry.get("act") or {}
            d["fx_windup_f"] = int(float(act.get("windup", 0.0)) * 60 + 0.5) if "windup" in act else -1
            d["fx_hit_f"] = [int(float(h) * 60 + 0.5) for h in (act.get("hits") or [])]
            d["fx_freeze_f"] = int(float(act.get("freeze", 0.0)) * 60 + 0.5) if "freeze" in act else -1
            d["fx_recovery_f"] = int(float(act.get("recovery", 0.0)) * 60 + 0.5) if "recovery" in act else -1
    if not d.get("grip_mode"):
        d["grip_mode"] = {"ferrum": "one_hand", "umbra": "daggers", "sagitta": "bow"}.get(str(d.get("type")), "none")
    return d


def attack_total(a: dict[str, Any]) -> int:
    return int(a["startup_f"]) + int(a["active_f"]) + int(a["recovery_f"])


# ---------------------------------------------------------------------------
# sprite JSON loader (schema 1 and the older flat hero_v1 format)
# ---------------------------------------------------------------------------


def _crop_cells(png: Path, cell: tuple[int, int], count: int, first: int = 0) -> list[np.ndarray]:
    img = np.asarray(Image.open(png).convert("RGBA"))
    cw, ch = cell
    out = []
    for i in range(first, first + count):
        x0 = i * cw
        if x0 + cw > img.shape[1]:
            out.append(np.zeros((ch, cw, 4), dtype=np.uint8))
        else:
            out.append(img[:ch, x0:x0 + cw].copy())
    return out


def _ticks_from_holds(holds: list[int]) -> list[int]:
    t2f: list[int] = []
    for i, h in enumerate(holds):
        t2f.extend([i] * max(1, int(h)))
    return t2f


def load_sprite(json_path: Path) -> dict[str, Anim]:
    json_path = Path(json_path)
    meta = json.loads(json_path.read_text(encoding="utf-8"))
    anims: dict[str, Anim] = {}
    raw = meta.get("animations", {})
    if raw and all(isinstance(v, dict) for v in raw.values()):
        for name, a in raw.items():
            cell = tuple(a.get("cell", meta.get("cell", [64, 64])))
            anchor = tuple(a.get("anchor", meta.get("anchor", [cell[0] // 2, cell[1]])))
            strip = json_path.parent / a["strip"] if a.get("strip") else json_path.with_suffix(".png")
            n = int(a.get("frames", len(a.get("drawings", []))))
            imgs = _crop_cells(strip, cell, n) if strip.exists() else [np.zeros((cell[1], cell[0], 4), np.uint8)] * n
            draws: list[Drawing] = []
            for k in range(n):
                d = (a.get("drawings") or [{}] * n)[k] if a.get("drawings") else {}
                draws.append(Drawing(
                    index=int(d.get("i", k)), img=imgs[k],
                    sockets={s: (float(p[0]), float(p[1])) for s, p in d.get("sockets", {}).items()},
                    tags=set(d.get("tags", [])), hold=int(d.get("hold", 1)),
                    weapon_front=bool(d.get("weapon_front", True))))
            t2f = [int(x) for x in a["tick_to_frame"]] if a.get("tick_to_frame") else _ticks_from_holds([d.hold for d in draws])
            wstrips: dict[str, list[np.ndarray]] = {}
            for tier, rel in (a.get("weapon_strips") or {}).items():
                wp = json_path.parent / rel
                if wp.exists():
                    wstrips[tier] = _crop_cells(wp, cell, n)
            anims[name] = Anim(
                name=name, cell=(int(cell[0]), int(cell[1])), anchor=(float(anchor[0]), float(anchor[1])),
                drawings=draws, tick_to_frame=t2f, phases={k: list(v) for k, v in (a.get("phases") or {}).items()},
                attack_id=str(a.get("attack_id", "")), loop=bool(a.get("loop", False)),
                strip_path=strip if strip.exists() else None, weapon_strips=wstrips,
                ticks_declared=int(a["ticks"]) if "ticks" in a else None)
        return anims
    # older flat format (hero_v1.json): one strip, frame_names, sockets keyed "<anim>_<i>" in cell coordinates
    cell = tuple(meta["cell"])
    anchor = tuple(meta["anchor"])
    strip = json_path.with_suffix(".png")
    names: list[str] = meta.get("frame_names", [])
    imgs = _crop_cells(strip, cell, len(names)) if strip.exists() else [np.zeros((cell[1], cell[0], 4), np.uint8)] * len(names)
    fps_map = meta.get("anim_fps", {})
    loops = meta.get("loop", {})
    for name, idxs in raw.items():
        fps = float(fps_map.get(name, meta.get("fps", 12)))
        hold = max(1, round(60.0 / fps))
        draws = []
        for k, gi in enumerate(idxs):
            socks = meta.get("sockets", {}).get(names[gi], {})
            draws.append(Drawing(
                index=k, img=imgs[gi],
                sockets={s: (float(p[0]) - anchor[0], float(p[1]) - anchor[1]) for s, p in socks.items()},
                hold=hold))
        anims[name] = Anim(
            name=name, cell=(int(cell[0]), int(cell[1])), anchor=(float(anchor[0]), float(anchor[1])),
            drawings=draws, tick_to_frame=_ticks_from_holds([d.hold for d in draws]),
            loop=bool(loops.get(name, False)), strip_path=strip if strip.exists() else None)
    return anims


# ---------------------------------------------------------------------------
# catalog / fx helpers
# ---------------------------------------------------------------------------


def res_path(p: str, base: Path | None = None) -> Path:
    if p.startswith("res://"):
        return ROOT / p[len("res://"):]
    q = Path(p)
    return q if q.is_absolute() or base is None else base / q


def load_catalog(path: Path | None = None) -> dict[str, Any]:
    default = path is None
    path = path or ROOT / "data" / "fx_catalog.json"
    cat = json.loads(Path(path).read_text(encoding="utf-8")) if Path(path).exists() else {}
    if default and _ARC_CATALOG_PATH.exists():  # Run 05: the arcs + finishers catalog (lane B) is merged in, like FxSpawner.EXTRA_CATALOGS
        cat.update(json.loads(_ARC_CATALOG_PATH.read_text(encoding="utf-8")))
    return cat


def angle_diff(a: float, b: float) -> float:
    d = (a - b + 180.0) % 360.0 - 180.0
    return d


def pick_variant(entry: dict[str, Any], facing: int, angle_deg: float) -> tuple[float, bool]:
    """Port of FxSpawner.pick_variant. Returns (sheet angle v, flip)."""
    face_left = facing < 0
    rad = math.radians(angle_deg)
    target = math.atan2(math.sin(rad), math.cos(rad) * (-1.0 if face_left else 1.0))
    best = (0.0, face_left)
    best_err = math.inf
    for v in entry.get("angles", [0]):
        for flip in (False, True):
            d = math.radians(180.0 - v if flip else v)
            err = abs(math.atan2(math.sin(d - target), math.cos(d - target))) + (0.0 if flip == face_left else 0.0001)
            if err < best_err:
                best_err, best = err, (float(v), flip)
    return best


def variant_dir(v: float, flip: bool) -> float:
    """Direction (deg, clockwise on screen, 0 = forward) an effect variant points when the hero faces right."""
    return 180.0 - v if flip else v


def fx_frames(entry: dict[str, Any], base: Path | None = None) -> list[list[np.ndarray]] | None:
    """Sheet -> [angle row][frame] RGBA arrays (None when the sheet is missing)."""
    sheet = res_path(str(entry.get("sheet", "")), base)
    if not sheet.is_file():
        return None
    img = np.asarray(Image.open(sheet).convert("RGBA"))
    w, h = (int(entry["size"][0]), int(entry["size"][1])) if entry.get("size") else (0, 0)
    if w == 0:
        return None
    rows = img.shape[0] // h
    cols = img.shape[1] // w
    return [[img[r * h:(r + 1) * h, c * w:(c + 1) * w] for c in range(cols)] for r in range(rows)]


def fx_pixel_set(frame: np.ndarray, pivot: tuple[int, int], spawn: tuple[float, float], flip: bool) -> set[tuple[int, int]]:
    """Opaque pixels of one effect frame placed with its pivot on `spawn` (offset-from-anchor coordinates, facing right)."""
    h, w = frame.shape[:2]
    ys, xs = np.nonzero(frame[..., 3] > 0)
    out = set()
    sx, sy = round(spawn[0]), round(spawn[1])
    for y, x in zip(ys.tolist(), xs.tolist()):
        dx = (pivot[0] - 1 - x) if flip else (x - pivot[0])
        out.add((sx + dx, sy + (y - pivot[1])))
    return out


# ---------------------------------------------------------------------------
# geometry helpers
# ---------------------------------------------------------------------------


def playback(anim: Anim) -> list[int]:
    """Drawing indices in the order they appear on screen (consecutive duplicates collapsed; loops wrap)."""
    seq: list[int] = []
    for f in anim.tick_to_frame:
        if not seq or seq[-1] != f:
            seq.append(f)
    return seq


def iou(a: np.ndarray, b: np.ndarray) -> float:
    inter = np.logical_and(a, b).sum()
    union = np.logical_or(a, b).sum()
    return float(inter) / float(union) if union else 1.0


def centroid(m: np.ndarray) -> tuple[float, float]:
    ys, xs = np.nonzero(m)
    return (float(xs.mean()), float(ys.mean())) if len(xs) else (0.0, 0.0)


def angle_of(p: tuple[float, float], pivot: tuple[float, float]) -> float:
    """Degrees, clockwise positive on screen (y down)."""
    return math.degrees(math.atan2(p[1] - pivot[1], p[0] - pivot[0]))


def strike_span(anim: Anim, atk: dict[str, Any] | None) -> tuple[int, int] | None:
    """(first, last) drawing index of the strike: the drawing before the first strike/smear/contact one through the last."""
    tagged = [d.index for d in anim.drawings if d.tags & STRIKE_TAGS]
    if tagged:
        return max(0, min(tagged) - 1), max(tagged)
    if atk:
        s, a = int(atk["startup_f"]), int(atk["active_f"])
        fr = [anim.tick_to_frame[t] for t in range(s, min(s + a, anim.ticks))]
        if fr:
            return max(0, min(fr) - 1), max(fr)
    return None


def first_strike_drawing(anim: Anim, atk: dict[str, Any] | None) -> int | None:
    tagged = [d.index for d in anim.drawings if d.tags & {"strike", "contact"}] or [d.index for d in anim.drawings if d.tags & STRIKE_TAGS]
    if tagged:
        return min(tagged)
    if atk and int(atk["startup_f"]) < anim.ticks:
        return anim.tick_to_frame[int(atk["startup_f"])]
    return None


def active_drawings(anim: Anim, atk: dict[str, Any]) -> list[int]:
    s, a = int(atk["startup_f"]), int(atk["active_f"])
    seen: list[int] = []
    for t in range(s, min(s + a, anim.ticks)):
        f = anim.tick_to_frame[t]
        if f not in seen:
            seen.append(f)
    return seen


def hit_rect_at(atk: dict[str, Any], k: int) -> list[float] | None:
    rects = atk.get("hit_rects") or []
    if not rects:
        return None
    r = rects[min(k, len(rects) - 1)]
    return [float(x) for x in r] if isinstance(r, list) and len(r) == 4 else None


# ---------------------------------------------------------------------------
# context
# ---------------------------------------------------------------------------


@dataclass
class Ctx:
    catalog: dict[str, Any]
    catalog_base: Path | None = None
    speeds_px_s: dict[str, float] = field(default_factory=dict)
    tier: str = ""
    logs: list[dict[str, Any]] = field(default_factory=list)
    tapes_dir: Path = ROOT / "tests" / "tapes"
    lint_cache: dict[str, Res] = field(default_factory=dict)
    attacks: dict[str, dict[str, Any]] = field(default_factory=dict)  # id -> AttackData (chain predecessors for latency)
    cache: dict[str, Any] = field(default_factory=dict)
    mirror: dict[str, Any] = field(default_factory=dict)  # tests/move_runner_test.gd's mirror log: attack id -> {right, left}


MIRROR_TOL_PX = 1.0  # a mirrored pivot or rect edge may be off by this many px (pixel snapping)
MIRROR_LOG = ROOT / "proofs" / "n1" / "motion_check" / "mirror_log.json"


DEFAULT_RUN_PX_S = 240.0


def read_tuning_speeds(path: Path | None = None) -> dict[str, float]:
    """Speeds from the default movement preset (data/tuning/presets/crisp.tres, else hero.tres)."""
    if path is None:
        crisp = ROOT / "data" / "tuning" / "presets" / "crisp.tres"
        path = crisp if crisp.exists() else ROOT / "data" / "tuning" / "hero.tres"
    out: dict[str, float] = {}
    if not Path(path).exists():
        return out
    txt = Path(path).read_text(encoding="utf-8")
    for key in ("run_speed_px_s", "walk_speed_px_s", "dash_speed_px_s", "dash_speed_px_f", "dash_speed_mult"):
        m = re.search(rf"^{key}\s*=\s*(-?[\d.]+)", txt, re.M)
        if m:
            out[key] = float(m.group(1))
    if "dash_speed_px_f" in out:
        out["dash_speed_px_s"] = out["dash_speed_px_f"] * 60.0
    return out


def loco_speed(name: str, ctx: Ctx) -> float | None:
    """px/s of the hero during a locomotion animation, or None when we have no speed profile for it."""
    if name.startswith(("run_start", "run_stop")):
        return None  # accelerating or braking: `--speed run=240` must not reach it through the prefix loop below
    for k, v in ctx.speeds_px_s.items():
        if name == k or name.startswith(k + "_"):
            return v
    run = ctx.speeds_px_s.get("_run", DEFAULT_RUN_PX_S)
    base = name.split("_")[0]
    if name.startswith(("run_start", "run_stop")):
        return None  # accelerating or braking: no constant speed to lock the feet to
    if base == "idle":
        return 0.0
    if base in ("run", "walk"):
        return run
    if base == "dash":
        return ctx.speeds_px_s.get("_dash", run * 1.15)
    return None


def is_air_anim(name: str) -> bool:
    return name.split("_")[0] in {"rise", "fall", "apex", "jump", "air", "flip", "glide", "wings", "pogo", "grapple", "dive"} \
        or "_air" in name or name.startswith("air")


# ---------------------------------------------------------------------------
# the 11 checks
# ---------------------------------------------------------------------------


def check_pops(mv: Move, ctx: Ctx) -> Res:
    anim = mv.anim
    if anim is None or not anim.drawings:
        return Res.grey("no strip")
    seq = playback(anim)
    pairs = list(zip(seq, seq[1:]))
    if anim.loop and len(seq) > 1:
        pairs.append((seq[-1], seq[0]))
    if not pairs:
        return Res.green("single drawing")
    bad: list[str] = []
    exempt = 0
    worst_iou, worst_shift = 1.0, 0.0
    for a, b in pairs:
        da, db = anim.drawings[a], anim.drawings[b]
        ma, mb = da.mask(), db.mask()
        v = iou(ma, mb)
        ca, cb = centroid(ma), centroid(mb)
        shift = math.hypot(cb[0] - ca[0], cb[1] - ca[1])
        if (db.tags & {"strike", "smear"}) or ("smear" in da.tags):
            exempt += 1
            continue
        worst_iou, worst_shift = min(worst_iou, v), max(worst_shift, shift)
        if v < POP_IOU or shift > POP_SHIFT:
            bad.append(f"{a}->{b}: IoU {v:.2f}, centre shift {shift:.1f} px")
    note = f"worst IoU {worst_iou:.2f}, worst shift {worst_shift:.1f} px" + (f", {exempt} strike/smear pair(s) exempt" if exempt else "")
    return Res.red(f"{len(bad)} pop(s); {note}", bad) if bad else Res.green(note)


def _move_speed_profile(mv: Move, ctx: Ctx) -> list[float] | None:
    """Hero horizontal speed in px per tick for each tick of the move (facing direction positive)."""
    anim = mv.anim
    assert anim is not None
    atk = mv.attack
    if atk is None:
        s = loco_speed(mv.anim_name, ctx)
        return None if s is None else [s / 60.0] * anim.ticks
    return attack_speed_profile(atk, anim.ticks, ctx)


def attack_speed_profile(atk: dict[str, Any], ticks: int, ctx: Ctx) -> list[float]:
    """Hero horizontal speed in px per tick for an attack (what HeroCombat does for its move_mode), facing positive."""
    mode = str(atk.get("move_mode", "none"))
    sp = float(atk.get("move_speed_px_s", 0.0)) / 60.0
    lo, hi = int(atk.get("move_from_f", 0)), int(atk.get("move_to_f", 0))
    if mode == "keep" and sp == 0.0:
        sp = ctx.speeds_px_s.get("_dash", DEFAULT_RUN_PX_S * 1.15) / 60.0
    if mode == "keep":
        # HeroCombat._keep_x: hold the entry speed in [lo, hi), blend to run speed over move_blend_f, then run speed while the direction is held
        run = ctx.speeds_px_s.get("_run", DEFAULT_RUN_PX_S) / 60.0
        end_v = min(sp, run)
        blend = max(int(atk.get("move_blend_f", 4)), 1)
        out = []
        for t in range(ticks):
            if t < lo:
                out.append(0.0)
            elif t < hi:
                out.append(sp)
            elif t < hi + blend:
                out.append(sp + (end_v - sp) * (t - hi + 1) / blend)
            else:
                out.append(end_v)  # the direction is held after the blend: run speed, no friction cliff
        return out
    return [sp if (mode == "lunge" and lo <= t < hi) else 0.0 for t in range(ticks)]


def check_foot(mv: Move, ctx: Ctx) -> Res:
    anim = mv.anim
    if anim is None:
        return Res.grey("no strip")
    if mv.attack is not None and str(mv.attack.get("situation")) in ("air",):
        return Res.na("airborne")
    if mv.attack is None and is_air_anim(mv.anim_name):
        return Res.na("airborne")
    if mv.attack is None and mv.anim_name.split("_")[0] in ("dash", "skid"):
        return Res.na("slides along the ground by design (not judged)")
    atk_mode = str(mv.attack.get("move_mode", "none")) if mv.attack is not None else "none"
    if atk_mode == "keep":
        # a keep move (dash slash) carries the dash speed: the feet slide by design, like dash and skid (not judged)
        return Res.na("keep move: slides at the carried dash speed by design (not judged)")
    prof = _move_speed_profile(mv, ctx)
    if prof is None:
        return Res.grey(f"no speed profile for '{mv.anim_name}' (pass --speed {mv.anim_name}=<px/s>)")
    # a lunge slides the feet while it runs; only the other frames are judged for a planted foot
    lunge_ticks: set[int] = set()
    if atk_mode == "lunge" and mv.attack is not None:
        lo_l, hi_l = int(mv.attack.get("move_from_f", 0)), int(mv.attack.get("move_to_f", 0))
        lunge_ticks = set(range(lo_l, hi_l))
    feet = [s for s in ("foot_l", "foot_r") if all(s in d.sockets for d in anim.drawings)]
    if not feet:
        return Res.grey("no foot_l/foot_r sockets")
    reps = 2 if anim.loop else 1
    T = anim.ticks
    ground_y = max(d.sockets[s][1] for d in anim.drawings for s in feet)
    worst, worst_stair, detail = 0.0, 0.0, []
    for s in feet:
        # world x of this foot at every tick (hero travels at the profile speed)
        hx = 0.0
        xs, planted, drw = [], [], []
        for t in range(T * reps):
            f = anim.tick_to_frame[t % T]
            fx, fy = anim.drawings[f].sockets[s]
            xs.append(hx + fx)
            planted.append(fy >= ground_y - 1.5 and (t % T) not in lunge_ticks)
            drw.append(f)
            hx += prof[t % T]
        t = 0
        while t < len(xs):
            if not planted[t]:
                t += 1
                continue
            u = t
            while u < len(xs) and planted[u]:
                u += 1
            # hold-centred samples: one per run of equal drawings inside the planted span
            samples, g = [], t
            while g < u:
                h = g
                while h < u and drw[h] == drw[g]:
                    h += 1
                samples.append(xs[(g + h - 1) // 2] if (h - g) % 2 else (xs[(g + h) // 2 - 1] + xs[(g + h) // 2]) / 2.0)
                g = h
            drift = (max(samples) - min(samples)) if len(samples) > 1 else 0.0
            stair = max(xs[t:u]) - min(xs[t:u])
            if drift > worst:
                worst = drift
            worst_stair = max(worst_stair, stair)
            if drift > FOOT_DRIFT + 1e-6:
                detail.append(f"{s}: planted over ticks {t}-{u - 1} drifts {drift:.1f} px (per-hold stair {stair:.1f})")
            t = u
    msg = f"worst planted drift {worst:.1f} px at {max(prof) * 60:.0f} px/s (stair inside holds {worst_stair:.1f})" + (f"; {len(lunge_ticks)} lunge tick(s) not judged" if lunge_ticks else "")
    return Res.red(msg, detail[:6]) if worst > FOOT_DRIFT + 1e-6 else Res.green(msg)


def _sweep_deg(tips: list[tuple[float, float]], pivot: tuple[float, float]) -> list[float]:
    angs = [angle_of(p, pivot) for p in tips]
    cum, out = 0.0, [0.0]
    for a, b in zip(angs, angs[1:]):
        cum += angle_diff(b, a)
        out.append(cum)
    return out


def check_swing(mv: Move, ctx: Ctx) -> Res:
    atk, anim = mv.attack, mv.anim
    if atk is None or str(atk.get("swing_kind", "none")) not in ("slash", "thrust"):
        return Res.na("not a melee swing")
    if anim is None:
        return Res.grey("no strip")
    tip_name = str(atk.get("tip_socket", "weapon_tip"))
    span = strike_span(anim, atk)
    if span is None:
        return Res.grey("no strike drawings (tag them strike/contact or give AttackData timing)")
    lo, hi = span
    tips = [anim.sock(i, tip_name) for i in range(len(anim.drawings))]
    if any(t is None for t in tips[: hi + 1]):
        return Res.grey(f"no {tip_name} socket on every drawing up to the strike")
    tips_f = [t for t in tips if t is not None]
    first = first_strike_drawing(anim, atk) or hi
    kind = str(atk["swing_kind"])
    if kind == "slash":
        pivot_name = next((n for n in ("shoulder_r", "chest") if anim.sock(lo, n) is not None), None)
        if pivot_name is None:
            pivot = anim.sock(lo, "hand_r")
            if pivot is None:
                return Res.grey("no chest/shoulder_r/hand_r socket to measure the arc around")
            pivot_name = "hand_r"
        pivots = [anim.sock(i, pivot_name) or anim.sock(lo, pivot_name) for i in range(hi + 1)]
        angs = [angle_of(tips_f[i], pivots[i]) for i in range(hi + 1)]  # type: ignore[arg-type]
        cum, c = [0.0], 0.0
        for a, b in zip(angs, angs[1:]):
            c += angle_diff(b, a)
            cum.append(c)
        d = int(atk.get("swing_dir", 1)) or 1
        sweep = d * (cum[hi] - cum[lo])
        detail = [f"sweep {sweep:.0f} deg around {pivot_name} over drawings {lo}-{hi} (need >= {SWEEP_DEG:.0f} {'clockwise' if d > 0 else 'counter-clockwise'})"]
        bad = []
        if sweep < SWEEP_DEG:
            bad.append(detail[0])
        wind = [d * cum[i] for i in range(0, first + 1)]
        if first < 1:
            return Res.grey("wind-up has only 1 drawing: the backward tip move cannot be measured")
        back = -min(wind)
        detail.append(f"wind-up: tip travels backward {back:.0f} deg (need >= {WINDUP_BACK_DEG:.0f})")
        if back < WINDUP_BACK_DEG:
            bad.append(detail[-1])
        return Res.red("; ".join(bad), detail) if bad else Res.green(f"sweep {sweep:.0f} deg, wind-up back {back:.0f} deg", detail)
    # thrust: straight travel along the thrust direction, backward during the wind-up
    ang = math.radians(float(atk.get("fx_angle_deg", 0.0)))
    u = (math.cos(ang), math.sin(ang))
    proj = [t[0] * u[0] + t[1] * u[1] for t in tips_f[: hi + 1]]
    i0 = min(range(0, first + 1), key=lambda i: proj[i])
    if first < 1:
        return Res.grey("wind-up has only 1 drawing: the backward tip move cannot be measured")
    back = proj[0] - min(proj[: first + 1])
    pts = tips_f[i0:hi + 1]
    travel = proj[hi] - proj[i0]
    chord = (pts[-1][0] - pts[0][0], pts[-1][1] - pts[0][1])
    clen = math.hypot(*chord) or 1.0
    dev = max(abs((p[0] - pts[0][0]) * chord[1] - (p[1] - pts[0][1]) * chord[0]) / clen for p in pts)
    detail = [f"thrust travel {travel:.1f} px along {math.degrees(ang):.0f} deg (need >= {THRUST_PX:.0f}), path deviation {dev:.1f} px",
              f"wind-up: tip moves back {back:.1f} px (need >= {WINDUP_BACK_PX:.0f})"]
    bad = []
    if travel < THRUST_PX or dev > max(3.0, 0.25 * clen):
        bad.append(detail[0])
    if back < WINDUP_BACK_PX:
        bad.append(detail[1])
    return Res.red("; ".join(bad), detail) if bad else Res.green(f"thrust {travel:.0f} px straight, wind-up back {back:.0f} px", detail)


def _dist(a: tuple[float, float] | None, b: tuple[float, float] | None) -> float | None:
    return None if a is None or b is None else math.hypot(a[0] - b[0], a[1] - b[1])


def check_grip(mv: Move, ctx: Ctx) -> Res:
    atk, anim = mv.attack, mv.anim
    if atk is None:
        return Res.na("not an attack")
    mode = str(atk.get("grip_mode", "none"))
    if mode in ("none", ""):
        return Res.na("no weapon grip")
    if anim is None:
        return Res.grey("no strip")
    bad: list[str] = []
    worst = 0.0
    n = len(anim.drawings)

    def need(pairs: list[tuple[str, tuple[str, ...]]], only: set[str] | None = None) -> Res | None:
        nonlocal worst
        for i in range(n):
            if only is not None and not (anim.drawings[i].tags & only):
                continue
            for hand, grips in pairs:
                h = anim.sock(i, hand)
                g = next((anim.sock(i, x) for x in grips if anim.sock(i, x) is not None), None)
                if h is None or g is None:
                    return Res.grey(f"drawing {i} lacks {hand} or {'/'.join(grips)}")
                d = _dist(h, g) or 0.0
                worst = max(worst, d)
                if d > GRIP_PX:
                    bad.append(f"drawing {i}: {hand} is {d:.1f} px from {grips[0]}")
        return None

    if mode == "one_hand":
        r = need([("hand_r", ("grip", "weapon_base"))])
    elif mode == "daggers":
        r = need([("hand_r", ("grip_r", "weapon_base", "grip")), ("hand_l", ("grip_l", "weapon_base_l"))])
    elif mode == "bow":
        r = need([("hand_l", ("bow_grip", "weapon_base", "grip"))])
        if r is None:
            r = need([("hand_r", ("bow_string",))], only={"draw", "hold"})
    else:
        return Res.grey(f"unknown grip_mode '{mode}'")
    if r is not None:
        return r
    return Res.red(f"{len(bad)} drawing(s) off the grip, worst {worst:.1f} px", bad[:8]) if bad else Res.green(f"hand on grip, worst {worst:.1f} px")


def _fx_entry(atk: dict[str, Any], ctx: Ctx) -> dict[str, Any] | None:
    fid = str(atk.get("fx_id", ""))
    return ctx.catalog.get(fid) if fid else None


def _contact_drawing(anim: Anim, atk: dict[str, Any]) -> int:
    s = int(atk["startup_f"])
    return anim.tick_to_frame[min(s, anim.ticks - 1)]


def _tip_dir_at_contact(anim: Anim, atk: dict[str, Any]) -> float | None:
    tip = str(atk.get("tip_socket", "weapon_tip"))
    c = _contact_drawing(anim, atk)
    prev = anim.sock(c - 1, tip) if c > 0 else None
    cur = anim.sock(c, tip)
    nxt = anim.sock(c + 1, tip) if c + 1 < len(anim.drawings) else None
    if cur is None:
        return None
    a, b = (prev, cur) if prev is not None and math.hypot(cur[0] - prev[0], cur[1] - prev[1]) >= 2.0 else (cur, nxt)
    if a is None or b is None or math.hypot(b[0] - a[0], b[1] - a[1]) < 2.0:
        span = strike_span(anim, atk)
        if not span:
            return None
        a, b = anim.sock(span[0], tip), anim.sock(span[1], tip)
        if a is None or b is None:
            return None
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def _densify(pts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    out: list[tuple[float, float]] = []
    for a, b in zip(pts, pts[1:]):
        n = max(1, int(math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]))))
        out.extend((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n))
    out.append(pts[-1])
    return out


def _densify_arc(pts: list[tuple[float, float]], centre: tuple[float, float], swing_dir: int) -> list[tuple[float, float]]:
    """Day 01: a blade swings AROUND the shoulder between two drawings, it does not travel the straight chord (two strike drawings
    110 deg apart have a chord 20 px inside the arc). Points are interpolated in angle and radius around `centre` (the chest the
    effect spawns on), the angle unwrapped in the swing direction."""
    out: list[tuple[float, float]] = []
    sd = 1 if swing_dir >= 0 else -1
    for a, b in zip(pts, pts[1:]):
        ra, rb = math.hypot(a[0] - centre[0], a[1] - centre[1]), math.hypot(b[0] - centre[0], b[1] - centre[1])
        ta, tb = math.atan2(a[1] - centre[1], a[0] - centre[0]), math.atan2(b[1] - centre[1], b[0] - centre[0])
        while sd * (tb - ta) < -1e-9:
            tb += 2 * math.pi * sd
        if abs(tb - ta) > 1.75 * math.pi:  # more than 315 deg: the drawings went the other way, keep the chord
            out.extend(_densify([a, b])[:-1])
            continue
        n = max(1, int(math.ceil(max(ra, rb) * abs(tb - ta) + abs(rb - ra))))
        for k in range(n):
            t = k / n
            r, th = ra + (rb - ra) * t, ta + (tb - ta) * t
            out.append((centre[0] + r * math.cos(th), centre[1] + r * math.sin(th)))
    out.append(pts[-1])
    return out


def fx_offset_verdict(atk: dict[str, Any]) -> tuple[str | None, str | None]:
    """(problem, accepted note). The effect origin is the socket + fx_offset, so |fx_offset| IS the origin error:
    <= 2 px passes, up to 16 px passes only with a written reason (AttackData.fx_offset_note), more fails."""
    off = atk.get("fx_offset") or [0.0, 0.0]
    d = math.hypot(float(off[0]), float(off[1]))
    sock = atk.get("fx_socket", "weapon_tip")
    note = str(atk.get("fx_offset_note", "") or "")
    if d <= FX_OFFSET_OK_PX + 1e-6:
        return None, None
    if d > FX_OFFSET_MAX_PX + 1e-6:
        return f"fx origin {d:.1f} px from the {sock} socket (max {FX_OFFSET_MAX_PX:.0f} even with a reason): re-pivot the sheet or pick another socket", None
    if not note:
        return f"fx origin {d:.1f} px from the {sock} socket (need <= {FX_OFFSET_OK_PX:.0f}) and no fx_offset_note says why", None
    return None, f"accepted deviation: origin {d:.1f} px off the {sock} socket ({note[:60]})"


def check_fx(mv: Move, ctx: Ctx) -> Res:
    atk, anim = mv.attack, mv.anim
    if atk is None:
        return Res.na("not an attack")
    fid = str(atk.get("fx_id", ""))
    if not fid and str(atk.get("input_kind")) == "parry":
        return Res.na("a parry spawns its flash only when it succeeds")
    if not fid:
        return Res.grey("AttackData has no fx_id")
    entry = ctx.catalog.get(fid)
    if entry is None:
        return Res.red(f"fx '{fid}' is not in data/fx_catalog.json")
    off_bad, off_note = fx_offset_verdict(atk)
    if off_bad:
        return Res.red(off_bad, [off_bad])  # a data fault: no strip needed to see it
    if anim is None:
        return Res.grey("no strip" + (f" ({off_note})" if off_note else ""))
    kind = str(entry.get("kind", "arc"))
    sock = str(atk.get("fx_socket", "weapon_tip"))
    spawn_f = int(atk.get("fx_spawn_f", -1))
    if spawn_f < 0:
        hit = list(atk.get("fx_hit_f") or [])
        spawn_f = int(atk["startup_f"]) - (int(hit[0]) if hit else 0)
    spawn_f = max(0, min(spawn_f, anim.ticks - 1))
    if kind in ("projectile", "bolt") or str(atk.get("swing_kind")) in ("shoot", "cast"):
        rel = int(atk.get("release_f", -1))
        rel = rel if rel >= 0 else spawn_f
        rel = min(rel, anim.ticks - 1)
        d_idx = anim.tick_to_frame[rel]
        p = anim.sock(d_idx, str(atk.get("projectile_socket") or sock))
        if p is None:
            return Res.grey(f"no {atk.get('projectile_socket') or sock} socket on the release drawing {d_idx}")
        bad = []
        tagged = [d.index for d in anim.drawings if "release" in d.tags]
        if tagged and d_idx not in tagged:
            bad.append(f"projectile leaves on drawing {d_idx} but the release drawing is {tagged}")
        refs = [n for n in ("hand_r", "hand_l", "bow_string", "cast_l", "cast_r") if n != (atk.get("projectile_socket") or sock) and anim.sock(d_idx, n)]
        near = min((_dist(p, anim.sock(d_idx, n)) or 0.0 for n in refs), default=0.0 if (atk.get("projectile_socket") or sock) in ("hand_r", "hand_l", "bow_string", "cast_l", "cast_r") else None)
        if near is None:
            return Res.grey("no hand/bow sockets on the release drawing")
        if near > FX_ORIGIN_PX:
            bad.append(f"projectile origin {near:.1f} px from the nearest hand/bow socket (need <= {FX_ORIGIN_PX:.0f})")
        return Res.red("; ".join(bad), bad) if bad else Res.green(f"leaves drawing {d_idx} within {near:.1f} px of a hand/bow socket" + (f"; {off_note}" if off_note else ""))
    # melee arc: angle and path coverage
    meas = _tip_dir_at_contact(anim, atk)
    if meas is None:
        return Res.grey("no tip sweep to compare the arc with")
    v, flip = pick_variant(entry, 1, float(atk.get("fx_angle_deg", 0.0)))
    eff = variant_dir(v, flip)
    err = abs(angle_diff(eff, meas))
    bad, detail = [], [f"arc variant points {eff:.0f} deg, tip sweeps {meas:.0f} deg at contact: off by {err:.0f} deg (need <= {FX_ANGLE_DEG})"]
    if fitted_arc(atk, entry):
        detail = ["fitted arc (drawn along this move's blade path): judged by the tip-path coverage, no angle variant"]
        err = 0.0
    elif err > FX_ANGLE_DEG:
        bad.append(detail[0])
    spawn_p = anim.sock(anim.tick_to_frame[spawn_f], sock)
    if spawn_p is not None:
        off = atk.get("fx_offset") or [0.0, 0.0]
        spawn_p = (spawn_p[0] + float(off[0]) + fx_lead_px(atk, _move_speed_profile(mv, ctx), spawn_f), spawn_p[1] + float(off[1]))
    frames = fx_frames(entry, ctx.catalog_base)
    cover = None
    if spawn_p is None:
        return Res.grey(f"no {sock} socket on the spawn drawing")
    if frames is not None:
        span = strike_span(anim, atk)
        tip = str(atk.get("tip_socket", "weapon_tip"))
        pts = [anim.sock(i, tip) for i in range(span[0], span[1] + 1)] if span else []
        prof = _move_speed_profile(mv, ctx)
        if span and prof and any(abs(s) > 1e-6 for s in prof):
            # the weapon tip travels with the hero but the effect stays where it spawned: move each tip point by the
            # hero's travel between the effect's spawn tick and the tick that drawing is shown
            moved_pts: list[tuple[float, float] | None] = []
            for i, pt in zip(range(span[0], span[1] + 1), pts):
                t_i = next((t for t in range(anim.ticks) if anim.tick_to_frame[t] == i), spawn_f)
                dx = travel_before(prof, spawn_f, t_i)
                moved_pts.append(None if pt is None else (pt[0] + dx, pt[1]))
            pts = moved_pts
        if span and all(p is not None for p in pts) and len(pts) >= 2:
            angs = list(entry.get("row_order") or entry.get("angles", [0]))
            row = angs.index(v) if v in angs else 0
            pivot = (int(entry["pivot"][0]), int(entry["pivot"][1]))
            px: set[tuple[int, int]] = set()
            for fr in frames[min(row, len(frames) - 1)]:
                px |= fx_pixel_set(fr, pivot, spawn_p, flip)
            clean = [p for p in pts if p is not None]
            if str(atk.get("swing_kind")) == "slash" and sock == "chest":
                path = _densify_arc(clean, spawn_p, int(atk.get("swing_dir", 1)))  # the blade goes round the chest the arc is centred on
            else:
                path = _densify(clean)
            hit = 0
            for (x, y) in path:
                xi, yi = round(x), round(y)
                if any((xi + dx, yi + dy) in px for dx in range(-3, 4) for dy in range(-3, 4)):
                    hit += 1
            cover = hit / len(path)
            detail.append(f"effect covers {cover * 100:.0f}% of the tip path (need >= {FX_PATH_COVER * 100:.0f}%)")
            if cover < FX_PATH_COVER:
                bad.append(detail[-1])
            ticks = fx_tip_cover_per_tick(atk, entry, frames, spawn_p, prof, spawn_f, anim)
            if ticks:
                txt = ", ".join(f"t{t} {'-' if c is None else f'{c * 100:.0f}%'}" for t, c in ticks)
                detail.append(f"per active tick (the effect frame shown on that tick vs that tick's tip path): {txt}")
                low = [f"t{t} {'no tip/effect' if c is None else f'{c * 100:.0f}%'}" for t, c in ticks if c is None or c < FX_TICK_COVER]
                if low:
                    bad.append(f"per-tick tip coverage under {FX_TICK_COVER * 100:.0f}% on {', '.join(low)}")
    off = atk.get("fx_offset") or [0.0, 0.0]
    detail.append(f"origin = {sock} socket on drawing {anim.tick_to_frame[spawn_f]} (spawn frame {spawn_f}) + fx_offset: {math.hypot(float(off[0]), float(off[1])):.1f} px off the socket")
    if off_note:
        detail.append(off_note)
    if bad:
        return Res.red("; ".join(bad), detail)
    return Res.green(f"arc within {err:.0f} deg" + (f", covers {cover * 100:.0f}% of the tip path" if cover is not None else ", sheet not found: path coverage not measured") + (f"; {off_note}" if off_note else ""), detail)


def travel_before(prof: list[float] | None, spawn_f: int, t: int) -> float:
    """Px the hero moved (facing positive) between the effect's spawn tick and tick t (negative before the spawn).
    Effects are spawned in world space and stay there; the hit rect and the weapon tip move with the hero."""
    if not prof:
        return 0.0
    n = len(prof)
    if t >= spawn_f:
        return float(sum(prof[min(spawn_f, n):min(t, n)]))
    return -float(sum(prof[min(t, n):min(spawn_f, n)]))


def fx_lead_px(atk: dict[str, Any], prof: list[float] | None, spawn_f: int) -> float:
    """AttackData.fx_lead_px: the effect spawns where the hero will be fx_lead_f frames later (moving moves only)."""
    lead = int(atk.get("fx_lead_f", 0))
    return travel_before(prof, spawn_f, spawn_f + lead) if lead > 0 else 0.0


def fx_tip_cover_per_tick(atk: dict[str, Any], entry: dict[str, Any], frames: list[list[np.ndarray]], spawn_p: tuple[float, float],
                          prof: list[float] | None, spawn_f: int, anim: "Anim") -> list[tuple[int, float | None]]:
    """Day 01 review (C1 item 1): [(active tick t, share of the tip's path INTO tick t that the effect frame shown on tick t
    covers)]. The path runs from the tip on tick t-1's drawing to the tip on tick t's drawing (around the chest for a chest-centred
    slash), so a smear on the blade or just behind it scores, one floating ahead of the blade or trailing far behind does not.
    The effect frame comes from fx_spawn_f and the sheet fps; tips are moved by the hero's travel since the spawn tick.
    None = no tip socket on that drawing or an empty effect frame."""
    v, flip = pick_variant(entry, 1, float(atk.get("fx_angle_deg", 0.0)))
    angs = list(entry.get("row_order") or entry.get("angles", [0]))
    row = frames[min(angs.index(v) if v in angs else 0, len(frames) - 1)]
    pivot = (int(entry["pivot"][0]), int(entry["pivot"][1]))
    fps = float(entry.get("fps", 30))
    tip = str(atk.get("tip_socket", "weapon_tip"))
    arc = str(atk.get("swing_kind")) == "slash" and str(atk.get("fx_socket", "")) == "chest"
    out: list[tuple[int, float | None]] = []
    s0 = int(atk["startup_f"])
    for k in range(int(atk["active_f"])):
        t = s0 + k
        if t >= anim.ticks:
            break
        fi = max(0, min(int(max(0, t - spawn_f) * fps / 60.0), len(row) - 1))
        px = fx_pixel_set(row[fi], pivot, spawn_p, flip)
        cur = anim.sock(anim.tick_to_frame[t], tip)
        if cur is None or not px:
            out.append((t, None))
            continue
        pts = [(cur[0] + travel_before(prof, spawn_f, t), cur[1])]
        prev = anim.sock(anim.tick_to_frame[t - 1], tip) if t > 0 else None
        if prev is not None:
            pts.insert(0, (prev[0] + travel_before(prof, spawn_f, t - 1), prev[1]))
        path = (_densify_arc(pts, spawn_p, int(atk.get("swing_dir", 1))) if arc else _densify(pts)) if len(pts) > 1 else pts
        hit = sum(1 for (x, y) in path if any((round(x) + dx, round(y) + dy) in px for dx in range(-3, 4) for dy in range(-3, 4)))
        out.append((t, hit / len(path)))
    return out


def fx_contact_coverage(atk: dict[str, Any], entry: dict[str, Any], frames: list[list[np.ndarray]], spawn_p: tuple[float, float],
                        prof: list[float] | None, spawn_f: int) -> list[tuple[int, float | None]]:
    """[(active frame k, share of the effect's pixels inside hit rects 0..k)] for every active frame. The effect frame shown
    at that tick comes from the sheet fps; it stays where it spawned, so the rects are shifted by the hero's travel since
    the spawn tick. None = that effect frame has no pixels. (Review round 2, item 2.) Day 01: a blade-fitted smear trails
    behind the tip over ground this swing already cut, so a pixel counts when it is inside the current rect OR one of the
    earlier rects of the same swing (the rects follow the blade in 3 pieces; the smear's tail lies in the piece before)."""
    v, flip = pick_variant(entry, 1, float(atk.get("fx_angle_deg", 0.0)))
    angs = list(entry.get("row_order") or entry.get("angles", [0]))
    row = frames[min(angs.index(v) if v in angs else 0, len(frames) - 1)]
    pivot = (int(entry["pivot"][0]), int(entry["pivot"][1]))
    fps = float(entry.get("fps", 30))
    out: list[tuple[int, float | None]] = []
    for k in range(int(atk["active_f"])):
        t = int(atk["startup_f"]) + k
        fi = max(0, min(int(max(0, t - spawn_f) * fps / 60.0), len(row) - 1))  # AnimatedSprite2D: a new frame every 60/fps ticks (floor)
        px = fx_pixel_set(row[fi], pivot, spawn_p, flip)
        r = hit_rect_at(atk, k)
        if not px or r is None:
            out.append((k, None))
            continue
        dx = travel_before(prof, spawn_f, t)
        rs = [hit_rect_at(atk, j) for j in range(k + 1)]
        rs = [q for q in rs if q is not None]
        inside = sum(1 for (x, y) in px if any(q[0] + dx <= x < q[0] + dx + q[2] and q[1] <= y < q[1] + q[3] for q in rs))
        out.append((k, inside / len(px)))
    return out


def check_hitbox(mv: Move, ctx: Ctx) -> Res:
    atk, anim = mv.attack, mv.anim
    if atk is None:
        return Res.na("not an attack")
    rects = atk.get("hit_rects") or []
    if not rects and int(atk.get("damage", 1)) == 0:
        return Res.na("deals no damage (a parry)")
    if not rects:
        return Res.grey("AttackData has no hit_rects")
    bad, detail = [], []
    # nothing behind the hero
    kind = str(atk.get("input_kind", "attack"))
    tol = {"up_attack": 8.0, "down_attack": 99.0, "dash_attack": DASH_BEHIND_PX}.get(kind, BEHIND_TOL_PX)  # overhead/underfoot rects are centred on the body
    if atk.get("radial"):
        tol = 999.0  # a burst around the caster (the Arcanum sigil burst) pushes away from him: it is meant to reach behind
    behind = [f"active frame {k}: rect x {r[0]:.0f}..{r[0] + r[2]:.0f} reaches behind the hero" for k, r in enumerate(rects)
              if r[0] < -tol and r[1] + r[3] > HEAD_Y and r[1] < KNEE_Y]  # above the head / along the floor: where a swing starts
    bad += behind
    if len(rects) > int(atk["active_f"]):
        bad.append(f"{len(rects)} hit_rects for {atk['active_f']} active frames")
    skipped: list[str] = []
    if anim is None:
        skipped.append("no strip: the live drawings and the effect coverage cannot be checked")
    if anim is not None:
        tagged = {d.index for d in anim.drawings if d.tags & STRIKE_TAGS}
        if tagged:
            act = set(active_drawings(anim, atk))
            extra, missing = sorted(act - tagged), sorted(tagged - act)
            detail.append(f"active drawings {sorted(act)} vs strike drawings {sorted(tagged)}")
            if extra:
                bad.append(f"hitbox is live on drawing(s) {extra} where the weapon is not striking")
            if missing:
                bad.append(f"strike drawing(s) {missing} have no live hitbox")
        else:
            skipped.append("drawings have no strike/smear/contact tags")
            detail.append("drawings have no strike/smear/contact tags: exact-drawing check skipped")
    fid = str(atk.get("fx_id", ""))
    entry = ctx.catalog.get(fid) if fid else None
    cov = None
    if entry and str(entry.get("kind")) in ("arc", "charged") and anim is not None:
        frames = fx_frames(entry, ctx.catalog_base)
        sock = str(atk.get("fx_socket", "weapon_tip"))
        spawn_f = int(atk.get("fx_spawn_f", -1))
        if spawn_f < 0:
            hh = list(atk.get("fx_hit_f") or [])
            spawn_f = int(atk["startup_f"]) - (int(hh[0]) if hh else 0)
        sp = anim.sock(anim.tick_to_frame[max(0, min(spawn_f, anim.ticks - 1))], sock)
        if sp is not None:
            off = atk.get("fx_offset") or [0.0, 0.0]
            sp = (sp[0] + float(off[0]) + fx_lead_px(atk, _move_speed_profile(mv, ctx), max(0, min(spawn_f, anim.ticks - 1))), sp[1] + float(off[1]))
        if frames is not None and sp is not None:
            sf = max(0, min(spawn_f, anim.ticks - 1))
            prof = _move_speed_profile(mv, ctx)
            per = fx_contact_coverage(atk, entry, frames, sp, prof, sf)
            seen = [(k, c) for k, c in per if c is not None]
            if seen:
                cov = min(c for _, c in seen)
                moved = abs(travel_before(prof, sf, int(atk["startup_f"]) + int(atk["active_f"]) - 1) - travel_before(prof, sf, int(atk["startup_f"])))
                detail.append("hitbox covers the effect per active frame (rect shifted by the hero's travel since the spawn): "
                              + ", ".join(f"cf{int(atk['startup_f']) + k}: {c * 100:.0f}%" for k, c in seen)
                              + f"; need >= {HIT_COVER * 100:.0f}% on every one (hero moves {moved:.0f} px over the active frames)")
                if cov < HIT_COVER:
                    bad.append(f"hitbox covers only {cov * 100:.0f}% of the effect at its worst active frame (hero travel {moved:.0f} px; need >= {HIT_COVER * 100:.0f}%)")
    if bad:
        return Res.red("; ".join(bad[:3]), detail + bad)
    if entry and str(entry.get("kind")) in ("arc", "charged") and cov is None and anim is not None:
        skipped.append("effect coverage not measured (sheet or spawn socket missing)")
    if skipped:
        return Res(GREY, "no verdict: " + "; ".join(skipped) + " (geometry is fine: nothing behind the hero)", detail)
    return Res.green("hitbox matches the strike" + (f", covers >= {cov * 100:.0f}% of the effect on every active frame" if cov is not None else ""), detail)


def check_timing(mv: Move, ctx: Ctx) -> Res:
    atk, anim = mv.attack, mv.anim
    if atk is None:
        return Res.na("not an attack")
    if anim is None:
        return Res.grey("no strip")
    bad, ok = [], []
    total = attack_total(atk)
    if anim.ticks != total:
        bad.append(f"strip is {anim.ticks} ticks, AttackData total is {total}")
    else:
        ok.append(f"{total} ticks")
    if anim.ticks_declared is not None and anim.ticks_declared != anim.ticks:
        bad.append(f"JSON says ticks={anim.ticks_declared} but tick_to_frame has {anim.ticks}")
    if anim.phases:
        s, a = int(atk["startup_f"]), int(atk["active_f"])
        want = {"startup": [0, s - 1], "active": [s, s + a - 1], "recovery": [s + a, total - 1]}
        for k, w in want.items():
            if k in anim.phases and list(anim.phases[k]) != w:
                bad.append(f"phase {k} is {anim.phases[k]} in the JSON, AttackData says {w}")
    st = first_strike_drawing(anim, atk if not any(d.tags & STRIKE_TAGS for d in anim.drawings) else None)
    tagged = [d.index for d in anim.drawings if d.tags & {"strike", "contact"}]
    if tagged:
        first_tick = next((t for t, f in enumerate(anim.tick_to_frame) if f == min(tagged)), None)
        if first_tick != int(atk["startup_f"]):
            bad.append(f"strike drawing {min(tagged)} first shows on tick {first_tick}, first active frame is {atk['startup_f']}")
        else:
            ok.append(f"strike drawing on tick {first_tick}")
    elif st is None:
        return Res.grey("no strike tags: strike-on-first-active-frame not checked")
    # fx act timing: AttackData copy must equal the catalog act at 60 Hz, and the effect's hit lands on the first active frame
    fid = str(atk.get("fx_id", ""))
    entry = ctx.catalog.get(fid) if fid else None
    if entry and entry.get("act"):
        act = entry["act"]
        for key, field_ in (("windup", "fx_windup_f"), ("freeze", "fx_freeze_f"), ("recovery", "fx_recovery_f")):
            if key in act and int(atk[field_]) >= 0 and abs(round(float(act[key]) * 60) - int(atk[field_])) > 1:
                bad.append(f"{field_} = {atk[field_]} but the pixelfx act says {round(float(act[key]) * 60)} f")
        hits = [round(float(h) * 60) for h in act.get("hits", [])]
        if hits and list(atk.get("fx_hit_f") or []) and abs(hits[0] - int(atk["fx_hit_f"][0])) > 1:
            bad.append(f"fx_hit_f {atk['fx_hit_f']} vs act hits {hits}")
        if hits:
            spawn_f = int(atk.get("fx_spawn_f", -1))
            base = spawn_f if spawn_f >= 0 else int(atk["startup_f"]) - hits[0]
            landing = min((base + h for h in hits), key=lambda f: abs(f - int(atk["startup_f"])))
            if abs(landing - int(atk["startup_f"])) > 1 and not fitted_arc(atk, entry):
                bad.append(f"no effect contact lands on the first active frame (contacts {[base + h for h in hits]}, first active {atk['startup_f']})")
            else:
                ok.append("effect contact on the first active frame")
    elif fid:
        ok.append("no act timing in the catalog")
    return Res.red("; ".join(bad[:3]), bad) if bad else Res.green(", ".join(ok))


# ---- Bridge logs: latency and judder ---------------------------------------


def _hero_rows(log: dict[str, Any]) -> list[dict[str, Any]]:
    """One flat dict per Bridge row: the Hero fields, plus atk/cf/hb from the Combat row and the drawing the hero
    sprite shows (anim, dr) from the Visual row when the log has them."""
    out = []
    for r in log.get("rows", []):
        if "Hero" not in r:
            continue
        row: dict[str, Any] = {"f": r["f"], **r["Hero"]}
        c = r.get("Combat")
        if c is not None:
            row.update({"atk": c.get("atk", ""), "cf": c.get("cf", -1), "hb": c.get("hb", False)})
            if "dr" in c:
                row["cdr"] = c["dr"]
        v = r.get("Visual")
        if v is not None:
            row.update({"anim": v.get("anim"), "dr": v.get("frame")})
        out.append(row)
    return out


def _tape_for(log: dict[str, Any], ctx: Ctx) -> dict[str, Any] | None:
    name = str(log.get("tape", ""))
    if not name:
        return None
    for p in ctx.tapes_dir.rglob(f"{name}.json"):
        try:
            return json.loads(p.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return None
    return None


ACTION_ALIASES = {"jump": ("jump",), "dash": ("dash", "roll"), "attack": ("attack", "attack_a", "attack_b"), "parry": ("parry",)}
PRESS_NAMES = ("attack", "attack_a", "attack_b", "parry")


NOT_SEEN = -1  # latency sample whose start row shows no new drawing in the log


def measure_move_latency(logs: list[dict[str, Any]], ctx: Ctx) -> dict[str, list[tuple[int, str]]]:
    """move id -> [(latency frames, where)]. Scoped PER MOVE by the Combat rows of the log: a move starts on the row
    where Combat.atk becomes its id with cf == 0 (MoveRunner shows its first drawing on that same frame). The press
    is the latest attack/parry press of the tape not used by an earlier move. A chained move (slash 2 and 3) is
    measured from the later of the press and the frame the previous move's cancel window opened, and frames the hero
    spent frozen in hit-stop (Hero.hitstop > 0) do not count."""
    out: dict[str, list[tuple[int, str]]] = {}
    for log in logs:
        tape = _tape_for(log, ctx)
        rows = _hero_rows(log)
        if not tape or not rows or "atk" not in rows[0]:
            continue
        holds = tape.get("holds", {})
        presses = sorted({int(sp[0]) for nm in PRESS_NAMES for sp in holds.get(nm, [])})
        byf = {r["f"]: r for r in rows}
        used: set[int] = set()
        prev: dict[str, Any] | None = None
        for r in rows:
            atk = str(r.get("atk", ""))
            starts = atk != "" and r.get("cf") == 0 and (prev is None or str(prev.get("atk", "")) != atk or int(prev.get("cf", -1)) > 0)
            if starts:
                f0 = int(r["f"])
                cands = [pf for pf in presses if pf <= f0 and pf not in used and f0 - pf <= 24]
                if cands:
                    pf = max(cands)
                    used.add(pf)
                    ready = pf
                    pa = str(prev.get("atk", "")) if prev is not None else ""
                    pd = ctx.attacks.get(pa)
                    if pd is not None and str(pd.get("next_id", "")) == atk and int(pd.get("cancel_from_f", -1)) >= 0:
                        for q in rows:  # the first row of the previous move at or past its cancel window
                            if str(q.get("atk", "")) == pa and int(q.get("cf", -1)) >= int(pd["cancel_from_f"]) and q["f"] < f0:
                                ready = max(ready, int(q["f"]))
                                break
                    lat = sum(1 for g in range(ready, f0) if int(byf.get(g, {}).get("hitstop", 0)) == 0)
                    # latency is press -> the frame the player SEES the move: the Combat.dr drawing label must be on the
                    # start row and differ from the row before it, else the start is known but the drawing was not seen
                    shown = "cdr" in r and bool(r.get("cdr")) and (prev is None or r.get("cdr") != prev.get("cdr"))
                    where = f"{log.get('tape')} f{pf}->f{f0}"
                    out.setdefault(atk, []).append((lat if shown else NOT_SEEN, where if shown else where + " (drawing not seen)"))
            prev = r
    return out


def measure_latency(logs: list[dict[str, Any]], ctx: Ctx) -> dict[str, list[tuple[int, str]]]:
    """action kind -> [(latency frames, where)]. Latency is press frame -> first frame the hero visibly reacts."""
    out: dict[str, list[tuple[int, str]]] = {"jump": [], "dash": [], "attack": [], "parry": [], "turn": []}
    for log in logs:
        tape, rows = _tape_for(log, ctx), _hero_rows(log)
        if not tape or not rows:
            continue
        byf = {r["f"]: r for r in rows}
        holds = tape.get("holds", {})
        for kind, names in ACTION_ALIASES.items():
            for nm in names:
                for span in holds.get(nm, []):
                    f0 = int(span[0])
                    prev = byf.get(f0 - 1)
                    if prev is None:
                        continue
                    if kind in ("attack", "parry"):
                        continue  # measured per move by measure_move_latency (Combat rows), not by action kind
                    if kind == "jump" and not prev.get("floor", True):
                        continue  # pressed in the air: it is buffered until landing, no reaction is expected
                    lat_s = None
                    for lat in range(0, 9):
                        r = byf.get(f0 + lat)
                        if r is None:
                            break
                        if (kind == "jump" and (r["vy"] < -1.0 and prev["vy"] >= -1.0 or r["state"] == "air" and prev["state"] != "air" and r["vy"] < 0)) \
                                or (kind == "dash" and r["state"] in ("dash", "roll") and prev["state"] not in ("dash", "roll")):
                            lat_s = lat
                            break
                    if lat_s is None:
                        continue
                    lat_v: int | None = lat_s  # then the drawing must really have changed (Visual row), when the log has one
                    if "anim" in prev:
                        lat_v = None
                        for lat in range(lat_s, 9):
                            r = byf.get(f0 + lat)
                            if r is None:
                                break
                            if (r.get("anim"), r.get("dr")) != (prev.get("anim"), prev.get("dr")):
                                lat_v = lat
                                break
                    if lat_v is not None:
                        out[kind].append((lat_v, f"{log.get('tape')} f{f0}"))
        for nm, sign in (("move_left", -1), ("move_right", 1)):
            for span in holds.get(nm, []):
                f0 = int(span[0])
                prev = byf.get(f0 - 1)
                if prev is None or prev.get("facing", sign) == sign or abs(prev.get("vx", 0.0)) < 1.0:
                    continue
                for lat in range(0, 9):
                    r = byf.get(f0 + lat)
                    if r is not None and r.get("facing") == sign:
                        out["turn"].append((lat, f"{log.get('tape')} f{f0}"))
                        break
    return out


def check_latency(mv: Move, ctx: Ctx) -> Res:
    if not ctx.logs:
        return Res.grey("no Bridge logs (--bridge)")
    kind = None
    base = mv.anim_name.split("_")[0]
    if mv.attack is not None:
        if "latency_moves" not in ctx.cache:
            ctx.cache["latency_moves"] = measure_move_latency(ctx.logs, ctx)
        mlats = ctx.cache["latency_moves"].get(str(mv.attack.get("id", "")), [])
        if not mlats:
            return Res.grey(f"no log shows '{mv.attack.get('id')}' starting from a press (--bridge)")
        unseen = [w for l, w in mlats if l == NOT_SEEN]
        mlats = [(l, w) for l, w in mlats if l != NOT_SEEN]
        if not mlats:
            return Res.grey(f"start only, drawing not seen: {len(unseen)} start(s) of '{mv.attack.get('id')}' in the logs but Combat.dr is missing or did not change on the start row ({unseen[0]})")
        mworst = max(mlats)
        mmsg = (f"{len(mlats)} press(es) of {mv.attack.get('id')}, worst {mworst[0]} f ({mworst[1]}), limit {LATENCY_F} f"
                + (f"; {len(unseen)} more start(s) not judged (drawing not seen)" if unseen else ""))
        return Res.red(mmsg, [f"{w}: {l} f" for l, w in mlats if l > LATENCY_F][:6]) if mworst[0] > LATENCY_F else Res.green(mmsg)
    elif base in ("rise", "jump", "takeoff"):
        kind = "jump"
    elif base == "dash":
        kind = "dash"
    elif base in ("turn", "skid", "stop"):
        kind = "turn"
    if kind is None:
        return Res.na("no input starts this animation")
    lats = measure_latency(ctx.logs, ctx).get(kind, [])
    if not lats:
        return Res.grey(f"no '{kind}' presses in the logs")
    limit = TURN_LATENCY_F if kind == "turn" else LATENCY_F
    worst = max(lats)
    msg = f"{len(lats)} {kind} press(es), worst {worst[0]} f ({worst[1]}), limit {limit} f"
    return Res.red(msg, [f"{w}: {l} f" for l, w in lats if l > limit][:6]) if worst[0] > limit else Res.green(msg)


def snapped_steps(vx_px_f: float, n: int = 60) -> list[int]:
    """Whole-pixel steps per frame when a position advances vx px/frame and is snapped to pixels."""
    x, last, out = 0.0, 0, []
    for _ in range(n):
        x += vx_px_f
        r = int(math.floor(x + 0.5))
        out.append(r - last)
        last = r
    return out


def _judder_pattern(steps: list[int]) -> bool:
    s = steps[2:]  # let the first rounding settle
    return len(set(s)) > 1


def check_judder(mv: Move, ctx: Ctx) -> Res:
    speeds: list[tuple[float, str]] = []
    if mv.attack is None:
        base = mv.anim_name.split("_")[0]
        if base not in ("run", "walk", "dash"):
            return Res.na("no constant-speed movement")
        s = loco_speed(mv.anim_name, ctx)
        if s is None:
            return Res.grey("no speed profile")
        speeds.append((s, "tuning"))
    else:
        if str(mv.attack.get("move_mode", "none")) not in ("lunge", "keep"):
            return Res.na("no constant-speed movement")
        s = float(mv.attack.get("move_speed_px_s", 0.0)) or ctx.speeds_px_s.get("_dash", DEFAULT_RUN_PX_S * 1.15)
        speeds.append((s, "AttackData"))
    # logs: windows of constant |vx| on the floor, only inside this move's own state and never across a hit-stop
    # freeze (x holds while vx stays: not judder, the hero is just frozen)
    where = speeds[0][1]
    bad = []
    own_id = str(mv.attack.get("id", "")) if mv.attack is not None else ""
    own_state = {"run": ("run",), "walk": ("walk", "run"), "dash": ("dash",)}.get(mv.anim_name.split("_")[0], ())
    for log in ctx.logs:
        rows = [r for r in _hero_rows(log) if int(r.get("hitstop", 0)) == 0
                and ((str(r.get("atk", "")) == own_id) if mv.attack is not None else (r.get("state") in own_state))]
        run = []
        for r in rows + [{"f": -1, "vx": 1e9, "floor": False}]:
            # a window is consecutive frames of one state: rows dropped by the filters above (a dash, a hit-stop freeze, another
            # state) end it, so a dash step of 56 px between two run rows is never read as run judder (night 01 D1 carry-over)
            if r.get("floor") and abs(r["vx"]) > 1 and (not run or (abs(r["vx"] - run[-1]["vx"]) < 0.01 and int(r["f"]) == int(run[-1]["f"]) + 1)):
                run.append(r)
                continue
            if len(run) >= 10:
                # Godot snaps a position to the pixel as floor(x + 0.5); Python's round() is banker's rounding (2.5 -> 2), which made
                # a clean 4 px/f run read 4,4,3,5 on a half pixel (builder 2 showed Momentum's run.judder was a false RED from it)
                steps = [int(math.floor(b["x"] + 0.5)) - int(math.floor(a["x"] + 0.5)) for a, b in zip(run, run[1:])]
                steps = [abs(s) for s in steps]
                if len(set(steps[1:-1])) > 1:  # the first step settles the rounding, the last one is the start of the decel
                    bad.append(f"{log.get('tape')} f{run[0]['f']}-{run[-1]['f']}: vx {run[0]['vx']:.1f} steps {steps[:8]}")
            run = [r] if r.get("floor") and abs(r["vx"]) > 1 else []
    for s, w in speeds:
        steps = snapped_steps(s / 60.0)
        if _judder_pattern(steps):
            bad.append(f"{w}: {s:.0f} px/s = {s / 60.0:.3f} px/f steps {steps[2:10]}...")
    msg = f"{speeds[0][0]:.0f} px/s = {speeds[0][0] / 60.0:.2f} px/f"
    return Res.red(f"judder: {bad[0]}", bad[:4]) if bad else Res.green(msg + (", logs checked" if ctx.logs else ""))


def check_mirror(mv: Move, ctx: Ctx) -> Res:
    anim = mv.anim
    if anim is None:
        # no strip, so the sockets cannot be judged (grey), but a hit rect or effect that does not mirror is a data fault
        r = check_mirror_measured(mv, ctx)
        if r.status == RED:
            return r
        if r.status == GREEN:
            return Res(GREY, "no strip: sockets not checked; " + r.msg.replace(" (sockets proxy ok)", ""), r.detail)
        return Res.grey("no strip")
    bad = []
    cw, ch = anim.cell
    ax, ay = anim.anchor
    for d in anim.drawings:
        for name, (x, y) in d.sockets.items():
            # the sprite flips inside its own cell (flip_h), so a socket must lie inside the cell to flip with it
            if not (-1 <= ax + x <= cw + 1 and -1 <= y + ay <= ch + 1):
                bad.append(f"drawing {d.index}: socket {name} ({x:.0f},{y:.0f}) lies outside the cell, so it cannot mirror")
    atk = mv.attack
    if atk is not None:
        for k, r in enumerate(atk.get("hit_rects") or []):
            mirrored = [-(r[0] + r[2]), r[1], r[2], r[3]]
            if mirrored[0] + mirrored[2] > BEHIND_TOL_PX + 0.001 and r[0] + r[2] > 0 and r[0] < -BEHIND_TOL_PX:
                bad.append(f"hit rect {k}: mirrored rect straddles the hero")
        entry = _fx_entry(atk, ctx)
        if entry and str(entry.get("kind", "arc")) in ("arc", "charged", "impact"):
            ang = float(atk.get("fx_angle_deg", 0.0))
            vr, fr = pick_variant(entry, 1, ang)
            vl, fl = pick_variant(entry, -1, ang)
            rel_r = variant_dir(vr, fr)  # facing-relative direction the facing-right variant points
            rel_l = 180.0 - variant_dir(vl, fl)  # screen direction of the facing-left variant, converted back to facing-relative
            if abs(angle_diff(rel_l, rel_r)) > FX_ANGLE_DEG:
                bad.append(f"fx '{atk['fx_id']}': facing left points {rel_l:.0f} deg (facing-relative), facing right {rel_r:.0f} deg")
    # The proxy above can only prove a mirror WRONG. A green needs measured data: the effect pivot and the hit rect of
    # every active frame, run facing right and facing left by tests/move_runner_test.gd (review round 2, item 5).
    if bad:
        return Res.red(f"{len(bad)} mirror problem(s) (proxy)", bad[:6])
    return check_mirror_measured(mv, ctx)


def check_mirror_measured(mv: Move, ctx: Ctx) -> Res:
    atk = mv.attack
    if atk is None:
        return Res.grey("no mirror measurement for a locomotion animation (sockets-in-cell proxy found nothing wrong)")
    data = (ctx.mirror.get("attacks") or {}).get(str(atk.get("id", "")))
    if not data:
        return Res.grey("no mirror measurement fed (--mirror-log; tests/move_runner_test.gd writes it); sockets-in-cell proxy found nothing wrong")
    right, left = data.get("right") or {}, data.get("left") or {}
    bad, notes = [], []
    rr, lr = right.get("rects") or [], left.get("rects") or []
    if len(rr) != len(lr):
        bad.append(f"{len(rr)} hit rect(s) facing right but {len(lr)} facing left")
    for k, (a, c) in enumerate(zip(rr, lr)):
        want = [-(a[0] + a[2]), a[1], a[2], a[3]]
        err = max(abs(c[i] - want[i]) for i in range(4))
        if err > MIRROR_TOL_PX + 1e-6:
            bad.append(f"active frame {k}: hit rect facing left {[round(x, 1) for x in c]} is not the mirror {[round(x, 1) for x in want]} of facing right")
    if rr:
        notes.append(f"{len(rr)} hit rect(s)")
    rf, lf = right.get("fx"), left.get("fx")
    if (rf is None) != (lf is None):
        bad.append("the effect spawns for one facing only")
    elif rf is not None and lf is not None:
        pr, pl = rf["pivot"], lf["pivot"]
        err = max(abs(pl[0] + pr[0]), abs(pl[1] - pr[1]))
        if err > MIRROR_TOL_PX + 1e-6:
            bad.append(f"effect pivot at ({pr[0]:.1f}, {pr[1]:.1f}) facing right but ({pl[0]:.1f}, {pl[1]:.1f}) facing left: off the mirror by {err:.1f} px")
        notes.append(f"effect pivot within {err:.1f} px")
    if bad:
        return Res.red(f"{len(bad)} mirror problem(s) (measured)", bad[:6])
    if not notes:
        return Res.grey("this move has neither a hit rect nor an effect to mirror")
    return Res.green("measured: " + ", ".join(notes) + " mirror between facings (sockets proxy ok)")


def check_pixels(mv: Move, ctx: Ctx) -> Res:
    anim = mv.anim
    if anim is None or anim.strip_path is None:
        return Res.grey("no strip file")
    key = str(anim.strip_path)
    if key not in ctx.lint_cache:
        try:
            import pixel_lint  # type: ignore[import-not-found]
            cfg = pixel_lint.Config()
            r = pixel_lint.lint_file(Path(anim.strip_path), cfg)
            if r.status == "ok":
                ctx.lint_cache[key] = Res.green("pixel_lint clean")
            elif r.status == "exempt":
                ctx.lint_cache[key] = Res.green(f"exempt: {r.exempt_reason}")
            else:
                ctx.lint_cache[key] = Res.red(f"{len(r.problems)} lint problem(s)", [f"{p.check}: {p.message}" for p in r.problems[:6]])
        except Exception as exc:  # noqa: BLE001
            ctx.lint_cache[key] = Res.grey(f"pixel_lint could not run: {exc}")
    return ctx.lint_cache[key]


CHECK_FUNCS = {
    "pops": check_pops, "foot": check_foot, "swing": check_swing, "grip": check_grip, "fx": check_fx,
    "hitbox": check_hitbox, "timing": check_timing, "latency": check_latency, "judder": check_judder,
    "mirror": check_mirror, "pixels": check_pixels,
}


# ---------------------------------------------------------------------------
# running + reporting
# ---------------------------------------------------------------------------


def build_moves(anims: dict[str, Anim], attacks: list[dict[str, Any]], only: str | None = None) -> list[Move]:
    moves: list[Move] = []
    claimed: set[str] = set()
    for a in attacks:
        an = str(a.get("sprite_anim", ""))
        anim = anims.get(an)
        if anim is None:
            alt = next((k for k, v in anims.items() if v.attack_id and v.attack_id.replace(".", "_") == str(a.get("id"))), None)
            anim = anims.get(alt) if alt else None
            an = alt or an
        claimed.add(an)
        moves.append(Move(name=str(a.get("id") or an), anim_name=an, anim=anim, attack=a))
    for name, anim in anims.items():
        if name not in claimed:
            moves.append(Move(name=name, anim_name=name, anim=anim, attack=None))
    if only:
        moves = [m for m in moves if m.name == only or m.anim_name == only]
    return moves


def run_checks(moves: list[Move], ctx: Ctx) -> None:
    for mv in moves:
        for name in CHECKS:
            try:
                mv.results[name] = CHECK_FUNCS[name](mv, ctx)
            except Exception as exc:  # noqa: BLE001  a crashing check must never read as green
                mv.results[name] = Res.red(f"check crashed: {type(exc).__name__}: {exc}")


COLORS = {GREEN: "\033[32m", RED: "\033[31;1m", GREY: "\033[90m", NA: "\033[90m"}
SHORT = {GREEN: "GREEN", RED: "RED", GREY: "grey", NA: "-"}


def render_table(moves: list[Move], color: bool = False) -> str:
    w0 = max([len(m.name) for m in moves] + [4])
    head = "move".ljust(w0) + "  " + " ".join(c[:7].ljust(7) for c in CHECKS)
    lines = [head, "-" * len(head)]
    for m in moves:
        cells = []
        for c in CHECKS:
            r = m.results.get(c, Res.grey())
            txt = SHORT[r.status].ljust(7)
            cells.append(f"{COLORS[r.status]}{txt}\033[0m" if color else txt)
        lines.append(m.name.ljust(w0) + "  " + " ".join(cells))
    return "\n".join(lines)


def render_markdown(moves: list[Move], title: str, extra: list[str] | None = None) -> str:
    n_red = sum(1 for m in moves for r in m.results.values() if r.status == RED)
    n_grey = sum(1 for m in moves for r in m.results.values() if r.status == GREY)
    n_green = sum(1 for m in moves for r in m.results.values() if r.status == GREEN)
    out = [f"# Motion check: {title}", "",
           f"{n_green} green, {n_red} red, {n_grey} grey (no data), checked by `tools/motion_check.py`. "
           "GREY means the data to judge it does not exist yet; it is never counted as passing.", "",
           "| move | " + " | ".join(CHECKS) + " |", "|---|" + "---|" * len(CHECKS)]
    mark = {GREEN: "GREEN", RED: "**RED**", GREY: "grey", NA: "-"}
    for m in moves:
        out.append(f"| {m.name} | " + " | ".join(mark[m.results.get(c, Res.grey()).status] for c in CHECKS) + " |")
    out.append("")
    for m in moves:
        lines = []
        for c in CHECKS:
            r = m.results.get(c)
            if r is None or r.status == NA:
                continue
            lines.append(f"- **{c}** {SHORT[r.status]}: {r.msg}")
            lines += [f"  - {d}" for d in r.detail[:8]]
        out += [f"## {m.name}", ""] + lines + [""]
        for img in m.images:
            out += [f"![{m.name} onion skin]({img.name})", ""]
    if extra:
        out += extra
    return "\n".join(out) + "\n"


def collect_attacks(path: Path | None) -> list[dict[str, Any]]:
    if path is None:
        path = ROOT / "data" / "attacks"
    p = Path(path)
    files = [p] if p.is_file() else sorted(p.glob("*.tres")) if p.is_dir() else []
    return [load_attack(f) for f in files]


def run(sprite: Path, attacks: Path | None = None, bridge: list[Path] | None = None, only: str | None = None,
        catalog: Path | None = None, speeds: dict[str, float] | None = None, tier: str = "",
        mirror: Path | None = None) -> tuple[list[Move], Ctx]:
    anims = load_sprite(sprite)
    atk = collect_attacks(attacks)
    cat_path = catalog or ROOT / "data" / "fx_catalog.json"
    tune = read_tuning_speeds()
    sp: dict[str, float] = {}
    if "run_speed_px_s" in tune:
        sp["_run"] = tune["run_speed_px_s"]
    if "dash_speed_px_s" in tune:
        sp["_dash"] = tune["dash_speed_px_s"]
    elif "run_speed_px_s" in tune and "dash_speed_mult" in tune:
        sp["_dash"] = tune["run_speed_px_s"] * tune["dash_speed_mult"]
    sp.update(speeds or {})
    logs = [json.loads(Path(b).read_text(encoding="utf-8")) for b in (bridge or [])]
    ctx = Ctx(catalog=load_catalog(cat_path), catalog_base=ROOT, speeds_px_s=sp, tier=tier, logs=logs)
    ctx.attacks = {str(x.get("id", "")): x for x in atk}
    mpath = mirror if mirror is not None else (MIRROR_LOG if MIRROR_LOG.exists() else None)
    if mpath is not None and Path(mpath).exists():
        ctx.mirror = json.loads(Path(mpath).read_text(encoding="utf-8"))
    moves = build_moves(anims, atk, only)
    run_checks(moves, ctx)
    return moves, ctx


def fit_report(sprite: Path, attacks: Path | None = None) -> str:
    """Markdown: for every attack with an arc effect, the share of the effect the hit rect covers on EACH active frame
    (effect frame of that tick, rect shifted by the hero's travel since the spawn, plus fx_lead_f), using the idle chest and
    feet sockets of `sprite` for the spawn point. Works before any Ferrum strip exists."""
    anims = load_sprite(sprite)
    idle = anims.get("idle")
    socks = {n: idle.sock(0, n) for n in ("chest", "feet")} if idle is not None else {}
    cat = load_catalog()
    tune = read_tuning_speeds()
    ctx = Ctx(catalog=cat, catalog_base=ROOT, speeds_px_s={"_run": tune.get("run_speed_px_s", DEFAULT_RUN_PX_S), "_dash": tune.get("dash_speed_px_s", 840.0)})
    lines = ["# Effect vs hit rect, per active frame", "",
             f"Sockets: idle drawing 0 of `{sprite.name}`. Need >= {HIT_COVER * 100:.0f}% on every active frame. The effect stays where it spawned; the rect travels with the hero.", "",
             "| move | spawn f | lead px | hero px/f over the active frames | coverage per active frame (cf: %) | worst |", "|---|---|---|---|---|---|"]
    for a in sorted(collect_attacks(attacks), key=lambda x: str(x.get("id"))):
        entry = cat.get(str(a.get("fx_id", "")))
        if not entry or not a.get("hit_rects") or entry.get("kind") not in ("arc", "charged") or not all(socks.values()):
            continue
        frames = fx_frames(entry, ROOT)
        if frames is None:
            continue
        prof = attack_speed_profile(a, attack_total(a), ctx)
        sf = int(a.get("fx_spawn_f", -1))
        if sf < 0:
            hh = list(a.get("fx_hit_f") or [])
            sf = max(0, int(a["startup_f"]) - (int(hh[0]) if hh else 0))
        base = socks[str(a.get("fx_socket", "chest"))]
        off = a.get("fx_offset") or [0.0, 0.0]
        lead = fx_lead_px(a, prof, sf)
        per = [(k, c) for k, c in fx_contact_coverage(a, entry, frames, (base[0] + float(off[0]) + lead, base[1] + float(off[1])), prof, sf) if c is not None]
        if not per:
            continue
        s0, n = int(a["startup_f"]), int(a["active_f"])
        speed = max(prof[s0:s0 + n]) if prof[s0:s0 + n] else 0.0
        w = min(c for _, c in per)
        lines.append(f"| {a['id']} | {sf} | {lead:.0f} | {speed:.1f} | " + ", ".join(f"cf{s0 + k}: {c * 100:.0f}" for k, c in per) + f" | **{w * 100:.0f}%** {'ok' if w >= HIT_COVER else 'RED'} |")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Red/green motion checks for sprite animations (night 01 section 12.1).")
    ap.add_argument("--sprite", type=Path, help="sprite JSON (default: newest assets/approved/hero/hero*.json)")
    ap.add_argument("--attacks", type=Path, default=None, help="AttackData .tres file or folder (default data/attacks)")
    ap.add_argument("--anim", default=None, help="only this move / animation")
    ap.add_argument("--bridge", type=Path, nargs="*", default=[], help="Bridge state logs (JSON) for latency and judder")
    ap.add_argument("--catalog", type=Path, default=None)
    ap.add_argument("--mirror-log", type=Path, default=None, help="facing +1/-1 effect and hit-rect numbers (default proofs/n1/motion_check/mirror_log.json, written by tests/move_runner_test.gd)")
    ap.add_argument("--id", default=None, help="proof folder name under proofs/n1/ (default: sprite stem)")
    ap.add_argument("--out", type=Path, default=None, help="output folder (default proofs/n1/<id>)")
    ap.add_argument("--tier", default="", help="weapon tier to overlay in the onion skin")
    ap.add_argument("--speed", action="append", default=[], help="NAME=px_per_second for a locomotion animation")
    ap.add_argument("--fit-report", type=Path, default=None, metavar="OUT.md", help="write the per-active-frame effect vs hit rect table (no strips needed) and exit")
    ap.add_argument("--no-images", action="store_true")
    ap.add_argument("--strict", action="store_true", help="GREY counts as a failure")
    ap.add_argument("-v", "--verbose", action="store_true")
    args = ap.parse_args(argv)

    sprite = args.sprite
    if sprite is None:
        cands = [p for p in (ROOT / "assets" / "approved" / "hero").glob("hero*.json") if "matid" not in p.name]
        if not cands:
            print("motion_check: no sprite JSON found; pass --sprite", file=sys.stderr)
            return 2
        sprite = max(cands, key=lambda p: p.stat().st_mtime)
    if args.fit_report is not None:
        args.fit_report.parent.mkdir(parents=True, exist_ok=True)
        args.fit_report.write_bytes(fit_report(sprite, args.attacks).encode("utf-8"))
        print(f"wrote {args.fit_report}")
        return 0
    speeds = {k: float(v) for k, _, v in (s.partition("=") for s in args.speed)}
    moves, ctx = run(sprite, args.attacks, args.bridge, args.anim, args.catalog, speeds, args.tier, args.mirror_log)
    pid = args.id or sprite.stem
    out_dir = args.out or ROOT / "proofs" / "n1" / pid
    if not args.no_images:
        try:
            import move_proof  # type: ignore[import-not-found]
            out_dir.mkdir(parents=True, exist_ok=True)
            anims = load_sprite(sprite)
            for mv in moves:
                if mv.anim is not None and mv.anim.drawings:
                    p = out_dir / f"onion_{mv.name}.png"
                    move_proof.onion_skin(mv.anim, mv.attack, p, tier=args.tier or None, catalog=ctx.catalog)
                    mv.images.append(p)
            del anims
        except Exception as exc:  # noqa: BLE001
            print(f"motion_check: onion skin failed: {exc}", file=sys.stderr)
    color = sys.stdout.isatty()
    print(render_table(moves, color))
    if args.verbose:
        for mv in moves:
            for c in CHECKS:
                r = mv.results[c]
                if r.status in (RED, GREY) or args.verbose:
                    print(f"  {mv.name}.{c} {SHORT[r.status]}: {r.msg}")
                    for d in r.detail[:6]:
                        print(f"      {d}")
    else:
        for mv in moves:
            for c in CHECKS:
                r = mv.results[c]
                if r.status == RED:
                    print(f"  RED {mv.name}.{c}: {r.msg}")
    out_dir.mkdir(parents=True, exist_ok=True)
    md = out_dir / "motion_check.md"
    md.write_text(render_markdown(moves, pid), encoding="utf-8", newline="\n")
    print(f"wrote {md.relative_to(ROOT) if md.is_relative_to(ROOT) else md}")
    reds = sum(1 for m in moves for r in m.results.values() if r.status == RED)
    greys = sum(1 for m in moves for r in m.results.values() if r.status == GREY)
    return 1 if reds or (args.strict and greys) else 0


if __name__ == "__main__":
    sys.exit(main())

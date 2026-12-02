// Morcant's own poses for hero_rig.js. Pose fields are the rig's (stock 38 px units, y negative up); feet are written in
// game pixels and divided by the scale, so the run cycle is foot-locked to the game's run speed.
// Locomotion is authored here (pixelfx has no idle / run / jump); attacks reuse the pixelfx acts' own poses.
import { STAND } from "./hero_rig.js";

export const HERO_PX = 48; // standing height, hair included
export const SCALE = 1.23; // stock 38 px rig -> 48 px tall with Morcant's hair and outline (measured by tools/hero_art/look_sheet.mjs)
const g = (px) => px / SCALE;

/** Standing easy: upright, feet under the hips, arms loose with a little bend. */
export const IDLE = { ...STAND, lean: 0.5, fx: 0.2, fy: -15.5, bx: 4.5, by: -15.5, ffx: g(-2), fbx: g(4) };

// ---- the run: 8 drawings, 2 game frames each (30 fps), at Crisp's 4 px/frame = 8 px per drawing.
// Each foot is planted for 3 drawings (+8, 0, -8 px: it moves back exactly 8 px a drawing, so it never slides),
// then swings for 5 (toe-off, heel kick, knee drive, reach, land). Drawings 3 and 7 are in the air.
export const RUN_FRAMES = 8, RUN_TICKS_PER_FRAME = 2, RUN_PX_PER_FRAME = 8;
const FOOT_X = [8, 0, -8, -13, -11, -2, 8, 12]; // game px from the hips, by drawing, for the near foot
const FOOT_UP = [0, 0, 0, 5, 12, 9, 6, 2]; // game px above the floor: heel kicks up behind, tucks under, reaches
const HIP_DROP = [2.2, 2.6, 2.2, 0.6]; // game px below standing, by drawing within a step (contact, down, push, air)
export function run(k) {
  const n = ((k % 8) + 8) % 8, m = (n + 4) % 8;
  const L = Math.cos((2 * Math.PI * (n + 0.5)) / 8); // +1 when the near leg is forward
  return {
    ...STAND,
    lean: 2.2,
    crouch: g(HIP_DROP[n % 4]),
    ffx: g(FOOT_X[n]), ffy: g(-4 * SCALE - FOOT_UP[n]), toeF: n === 2,
    fbx: g(FOOT_X[m]), fby: g(-4 * SCALE - FOOT_UP[m]), toeB: m === 2,
    // arms pump against the legs, elbows bent: the forward hand rides high, the back hand low
    fx: 1.5 - 7 * L, fy: -20.5 + 3 * L,
    bx: 3 + 7 * L, by: -20.5 - 3 * L,
  };
}

// ---- air, landing, dash (y: -1 marks a pose as airborne for the rig: nothing is clipped at the floor). In the air the hips stay
// at standing height (the collision box doesn't shrink); the feet come up.
/** Jump rise: the near knee drives up, the far leg trails, the near arm reaches up, the far arm swings back. */
export const RISE = { ...STAND, y: -1, lean: 0.5, ffx: g(5), ffy: g(-4 * SCALE - 9), fbx: g(-3), fby: g(-4 * SCALE - 2), fx: 5, fy: -30, bx: -2, by: -18 };
/** Fall: legs hang a little apart, the arms come up and out for balance. */
export const FALL = { ...STAND, y: -1, lean: -0.5, ffx: g(4), ffy: g(-4 * SCALE - 3), fbx: g(-4), fby: g(-4 * SCALE - 1), fx: -5, fy: -26, bx: 9, by: -27 };
/** Landing: two drawings, a deep give and the push back up. */
export const LAND = [
  { ...STAND, crouch: g(6), lean: 2.5, ffx: g(5), fbx: g(-5), fx: 4, fy: -14, bx: 8, by: -15 },
  { ...STAND, crouch: g(2.5), lean: 1.2, ffx: g(3), fbx: g(-3), fx: 1, fy: -15, bx: 6, by: -15.5 },
];
/** Dash: a low lunge, back foot on its toes, arms swept back. A full-body drawing (no layers), so the dash trail copies all of him. */
export const DASH = { ...STAND, crouch: g(4), lean: 6, ffx: g(10), fbx: g(-11), toeB: true, fx: -8, fy: -19, bx: -3, by: -21 };

// ---- aiming: 16 angles across the front half, straight down (-90) to straight up (+90), 12 degrees apart.
// The back half is the same drawings with flip_h (the hero always faces the mouse).
export const AIM_ANGLES = Array.from({ length: 16 }, (_, i) => -90 + i * 12);
const SHOULDER_Y = -28.5; // stock units: where the near shoulder sits when standing
/** The sword's contact frame pointed at `deg` (0 = forward, +90 = up): arm out from the shoulder, blade along the aim. */
export function swordAim(deg, base = IDLE) {
  const a = (deg * Math.PI) / 180, reach = 12.5;
  return { ...base, weapon: "sword", fx: reach * Math.cos(a), fy: SHOULDER_Y - reach * Math.sin(a), sa: -a, bx: -3.5, by: -18.5, lean: 1 };
}

// ---- sword hits 1-3: the pixelfx sword-combo act's own poses (melee/sword-slash, double-slash, heavy-cleave), retimed to our
// AttackData (data/attacks/ferrum_slash_*.tres: startup / active / recovery in 60 Hz ticks) and turned towards the aim.
// Only the upper body is drawn from these (legs come from movement), so the act's walk-forward (x), crouch and feet are dropped;
// MoveRunner does the hit-stop, so the act's freezes and end holds are cut. The contact drawing is up on the hit tick.
import * as SLASH from "../melee/sword-slash.js";
import * as DOUBLE from "../melee/double-slash.js";
import * as CLEAVE from "../melee/heavy-cleave.js";
const ACT_KEYS = ["lean", "fx", "fy", "bx", "by", "sa", "armsFront", "two", "weapon", "turn", "twist"];
/** The hands and blade of act key `k` of `act` (keeps upper-body fields only, on the idle legs). */
const actPose = (act, k, extra = {}) => {
  const src = act.act.poses[k][1], out = { ...IDLE };
  for (const f of ACT_KEYS) if (src[f] !== undefined) out[f] = src[f];
  return { ...out, weapon: "sword", ...extra };
};
/** Hit drawings, each a pose track: drawings and a tick table that matches the AttackData (contact drawing on the hit tick). */
export const SWORD_HITS = {
  // slash 1: blade back past the head, snaps up-forward, cuts down through (contact), recovers to guard. 3 + 9 + 8 = 20 ticks.
  slash_1: { poses: [actPose(SLASH, 1), actPose(SLASH, 3), actPose(SLASH, 4), actPose(SLASH, 6)], t2f: [0, 0, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3], contact: 2 },
  // slash 2: the double slash's rising second cut: from low, through level (contact), up past the shoulder. 3 + 10 + 9 = 22.
  slash_2: { poses: [actPose(DOUBLE, 5), actPose(DOUBLE, 6), actPose(DOUBLE, 7), actPose(DOUBLE, 8)], t2f: [0, 0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3], contact: 1 },
  // slash 3: the cleave with one sword in two hands: overhead, snaps over, chops down to the floor (contact). 3 + 10 + 15 = 28.
  slash_3: { poses: [actPose(CLEAVE, 3), actPose(CLEAVE, 4), actPose(CLEAVE, 6), actPose(CLEAVE, 8)], t2f: [0, 0, 1, 1, ...Array(12).fill(2), ...Array(12).fill(3)], contact: 2 },
};
/** A pose turned towards aim `deg` (0 = the act's own forward, +90 = up): both hands go round the shoulder, the blade turns with them. */
export function aimed(pose, deg) {
  const a = (deg * Math.PI) / 180, c = Math.cos(a), s = Math.sin(a), sx = -1, sy = SHOULDER_Y;
  const rot = (x, y) => { const dx = x - sx, dy = y - sy; return [sx + dx * c + dy * s, sy - dx * s + dy * c]; };
  const [fx, fy] = rot(pose.fx, pose.fy), [bx, by] = rot(pose.bx, pose.by);
  return { ...pose, fx, fy, bx, by, sa: (pose.sa ?? 0) - a };
}

// ---- Day 02 A: the upper body always points at the mouse (GG). The stance at aim `deg`: the sword hand out towards the aim
// with the elbow bent, the blade along the aim, the head looking that way. `air` lifts the hair (streams up in a jump).
export function aimStance(deg, air = false) {
  const a = (deg * Math.PI) / 180, reach = 10.5;
  return {
    ...IDLE, ...(air ? { y: -1, hair: 0.8 } : {}), weapon: "sword", lean: 1,
    fx: -1 + reach * Math.cos(a), fy: SHOULDER_Y - reach * Math.sin(a), sa: -a,
    bx: 4.5 + Math.max(0, Math.sin(a)) * 2, by: -16.5 - Math.max(0, Math.sin(a)) * 3,
    hy: Math.max(-3, Math.min(3, -deg / 25)),
  };
}

/** Night 02: magic = empty hands. The near hand out towards the aim with an open palm, the far hand relaxed. No sword, nothing stowed. */
export function magicStance(deg, air = false) {
  const { weapon, sa, ...s } = aimStance(deg, air);
  void weapon; void sa;
  const a = (deg * Math.PI) / 180, reach = 13.5; // long enough that the hand clears his face when the mouse is above him
  return { ...s, lean: 1.2, fx: -1 + reach * Math.cos(a), fy: SHOULDER_Y - reach * Math.sin(a), bx: 3.5, by: -19, ...(air ? { coat: 0.6 } : {}) };
}

// ---- Day 02 B: air and landing, legs layer (drawn frames, never runtime scale). `coat` lifts the coat tail in the air.
const air = (o) => ({ ...STAND, y: -1, ...o });
/** Rise: take-off then the knee drive (2 drawings). */
export const RISE2 = [
  air({ lean: 0.5, ffx: g(3), ffy: g(-4 * SCALE - 4), fbx: g(-2), fby: g(-4 * SCALE - 1), coat: 0.2 }),
  { ...RISE, coat: 0.35 },
];
/** Apex float: a loose tuck, the coat lifting and settling (3-drawing loop). */
export const APEX3 = [0.55, 0.8, 0.65].map((c, i) => air({ lean: 0, ffx: g(4 + (i === 1 ? 1 : 0)), ffy: g(-4 * SCALE - 8 - (i === 1 ? 1 : 0)), fbx: g(-1), fby: g(-4 * SCALE - 6), coat: c }));
/** Fall: legs hang apart, the coat streams up (2-drawing loop). */
export const FALL2 = [
  { ...FALL, coat: 0.9 },
  { ...FALL, ffx: g(5), fbx: g(-5), fby: g(-4 * SCALE - 2), coat: 1.0 },
];
/** Hard land (a fall of about half a second or more): a deeper squash in 3 drawings. */
export const HARD_LAND = [
  { ...STAND, crouch: g(9.5), lean: 4.5, ffx: g(7), fbx: g(-6), fx: 6, fy: -10, bx: 9, by: -11 },
  { ...STAND, crouch: g(6.5), lean: 3, ffx: g(6), fbx: g(-5), fx: 4, fy: -13, bx: 8, by: -14 },
  { ...STAND, crouch: g(3), lean: 1.5, ffx: g(3), fbx: g(-3), fx: 1, fy: -15, bx: 6, by: -15.5 },
];

// ---- Day 02 (GG): an idle animation, a better stance standing and running, and the push-off when he starts running.
/** Idle: a grounded stance (feet apart, knees soft) breathing in 4 drawings; the aiming upper body rides the hips up and down. */
export const IDLE_LOOP = [1.0, 1.5, 2.0, 1.5].map((c, i) => ({ ...IDLE, crouch: g(c), lean: 0.8, ffx: g(-3), fbx: g(5), coat: [0.04, 0.08, 0.12, 0.08][i] }));
/** Run start: the push-off (2 drawings), body low and leaning into the first steps. */
export const RUN_START = [
  { ...STAND, crouch: g(4), lean: 5, ffx: g(7), fbx: g(-8), toeB: true, coat: 0.15, fx: -6, fy: -19, bx: 8, by: -22 },
  { ...STAND, crouch: g(3), lean: 4, ffx: g(-3), ffy: g(-4 * SCALE - 5), fbx: g(6), coat: 0.25, fx: 5, fy: -22, bx: -2, by: -18 },
];
/** The running stance at aim `deg`: leaning into the run, sword still on the aim, the free arm pumping (phase 0 / 1). */
export function runStance(deg, phase) {
  const s = aimStance(deg);
  return { ...s, lean: 2.6, bx: phase ? -2 : 8, by: phase ? -17.5 : -21.5, hy: s.hy + 0.4 };
}

// ---- Day 02 D: magic with the hands up (GG). The pixelfx fireball-throw act's beats (hold the hand in, thrust it out,
// follow through), retimed to the Arcanum bolt (startup 5, active 1, recovery 9 = 15 ticks) and pointed at the aim: the
// casting arm reaches out to the mouse with an open palm (no sword), the bolt leaves the palm on tick 5, then a small arm
// recoil. "bolt_r" casts with the near (right) hand, "bolt_l" with the far (left) hand; they alternate.
const FAR_SHOULDER = [3, -29];
const toward = (pivot, deg, r) => { const a = (deg * Math.PI) / 180; return [pivot[0] + r * Math.cos(a), pivot[1] - r * Math.sin(a)]; };
export function castPoses(deg, near) {
  const piv = near ? [-1, SHOULDER_Y] : FAR_SHOULDER, look = Math.max(-3, Math.min(3, -deg / 25));
  const beat = (r, off, lean) => {
    const [x, y] = toward(piv, deg + off, r);
    return near ? { ...IDLE, lean, hy: look, fx: x, fy: y, bx: lean > 1 ? -3 : 6, by: lean > 1 ? -22 : -20 }
      : { ...IDLE, lean, hy: look, bx: x, by: y, fx: lean > 1 ? -6 : -3, fy: lean > 1 ? -20 : -18 };
  };
  return [beat(7, -25, -1), beat(14.5, 0, 2.5), beat(11.5, 6, 0.5)];
}
export const CAST_T2F = [0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2];
export const CAST_RELEASE = 1; // the drawing up when the bolt leaves the palm (tick 5)

// ---- Day 02 (GG: "the sword attack looks awkward"): the hits sampled from the pixelfx acts with the library's own blending
// (act.js lerpPose + its eases, snaps on the release and contact keys), retimed to our ticks, at our 30 fps drawing rate,
// ending eased back into the aim stance. Upper-body fields only (the legs come from movement).
import { lerpPose } from "../../core/act.js";
const EASE = { out: (u) => 1 - (1 - u) * (1 - u), in: (u) => u * u, line: (u) => u, smooth: (u) => u * u * (3 - 2 * u) };
const upperOf = (p) => { const out = { ...IDLE }; for (const f of ACT_KEYS) if (p[f] !== undefined) out[f] = p[f]; return { ...out, weapon: "sword" }; };
/** Pose at tick t on a track [[tick, pose, how]...]: "snap" jumps on its key, others blend (eased) in 2-tick steps. */
function trackAt(track, t) {
  if (t <= track[0][0]) return track[0][1];
  for (let i = 0; i < track.length - 1; i++) {
    const [t0, a] = track[i], [t1, b, how] = track[i + 1];
    if (t >= t1) continue;
    if (how === "snap") return a;
    const stepped = t0 + Math.floor((t - t0) / 2) * 2;
    return lerpPose(a, b, (EASE[how] ?? EASE.smooth)((stepped - t0) / (t1 - t0)));
  }
  return track[track.length - 1][1];
}
/** Drawings + tick table of a track over `ticks` ticks (identical neighbouring samples share a drawing). */
function sampleTrack(track, ticks) {
  const poses = [], t2f = [];
  let last = "";
  for (let t = 0; t < ticks; t++) {
    const p = trackAt(track, t), key = JSON.stringify(p);
    if (key !== last) { poses.push(p); last = key; }
    t2f.push(poses.length - 1);
  }
  return { poses, t2f };
}
const K = (act, k) => upperOf(act.act.poses[k][1]);
/** The three hits as tracks in ticks (contact on tick 4 = the AttackData's fx_hit_f), the last key = the aim stance (filled per aim). */
export const SWORD_TRACKS = {
  // sword-slash: blade back past the head, snaps up through the cut, down through the target, settles, recovers. 3 + 9 + 8
  slash_1: { ticks: 20, keys: [[0, K(SLASH, 1)], [2, K(SLASH, 2)], [3, K(SLASH, 3), "snap"], [4, K(SLASH, 4), "snap"], [9, K(SLASH, 5), "out"], [14, K(SLASH, 6)], [19, "STANCE"]] },
  // double-slash's rising second cut: low, through level (contact), up past the shoulder, holds high, back. 3 + 10 + 9
  slash_2: { ticks: 22, keys: [[0, K(DOUBLE, 4)], [2, K(DOUBLE, 5)], [4, K(DOUBLE, 6), "snap"], [6, K(DOUBLE, 7), "snap"], [12, K(DOUBLE, 8), "out"], [21, "STANCE"]] },
  // heavy-cleave with one sword in two hands: raise overhead, hold, snap over, chop to the floor (contact), settle, back. 3 + 10 + 15
  slash_3: { ticks: 28, keys: [[0, K(CLEAVE, 2)], [2, K(CLEAVE, 3)], [3, K(CLEAVE, 4), "snap"], [4, K(CLEAVE, 6), "snap"], [12, K(CLEAVE, 7), "out"], [20, K(CLEAVE, 8)], [27, "STANCE"]] },
};
/** One hit at aim `deg`: every key turned to the aim, the last key the aim stance itself, sampled at 30 fps. */
export function swordHit(name, deg) {
  const tr = SWORD_TRACKS[name];
  const keys = tr.keys.map(([t, p, how]) => [t, p === "STANCE" ? aimStance(deg) : aimed(p, deg), how]);
  return sampleTrack(keys, tr.ticks);
}
/** Air swing (GG: the air attack looked awkward): the legs tuck up under the cut, knees forward, coat lifted. */
export const AIR_SWING = air({ lean: 1.5, ffx: g(6), ffy: g(-4 * SCALE - 12), fbx: g(1), fby: g(-4 * SCALE - 9), coat: 0.7 });

// Morcant on pixelfx's fighter: a fork of tools/pixelfx/src/core/rig.js (0.3.0) for Project Calamity (Demo 3, Day 02).
// Changes from the vendored rig: a global scale (setScale), the costume (palette ramps per material, messy hair, a face that
// shows, jacket with gold trim, satchel and strap, hand wraps, boots), a shorter sword, an eye, part ids in the output and a
// layer filter (posedLayer with LEGS / UPPER). The vendored rig.js stays identical to upstream. pixelfx by Patch, MIT.
//
// The character who acts: a real skeleton in 3D, drawn down to pixels the way Dead Cells makes its sprites. Bones have
// fixed lengths and hang from each other, pelvis to spine to chest to shoulders, so the body can twist, bend and turn round,
// and depth decides what's in front. A pose only says where the hands and feet should be and how the body is carrying
// itself; the solver works out every joint, and the renderer shades it into a few flat tones with one clean ink line.
//
// Coordinates: x right, y up, z towards the viewer, in pixels, the feet at the origin. Poses are in screen terms (y negative
// is up), as effects are. The character faces +x with his right side towards the viewer, so the right hand is the near one.
//
// A rendered pose also knows, for each of its pixels, which pixel of the standing character it came from (`src`). That
// is what lets an effect drawn on the standing body (frost, poison, a scan line) follow the body wherever it goes.

import { hex } from "../../core/color.js";
import { DUMMY_PAL } from "../../core/actor.js";

const PAL = Object.fromEntries(Object.entries(DUMMY_PAL).map(([k, v]) => [k, hex(v) >>> 0]));
const INK = hex("#0b0912") >>> 0, SEAM = hex("#1a1526") >>> 0, MARK = 0;
const RMP = (a) => a.map((v) => hex(v) >>> 0);
export const MT = { shell: 0, core: 1, steel: 2, skin: 3, hair: 4, jacket: 5, pants: 6, boots: 7, wrap: 8, leather: 9, gold: 10, strap: 11 };
const RAMPS = [null, null, null,
  RMP(["#f8f2e0", "#efb893", "#efb893", "#c07a62"]), // skin (Night 02: light, not brown: white highlight, skin_light for lit and mid tones, skin_mid only in the deepest shade)
  RMP(["#2e2742", "#1a1526", "#1a1526", "#0b0912"]), // hair: black, a dusk sheen on top
  RMP(["#766c98", "#4a4166", "#2e2742", "#1a1526"]), // jacket (hero_cloth): one step lighter than the spike so he reads on dark rooms
  RMP(["#4a4166", "#2e2742", "#1a1526", "#1a1526"]), // trousers: a step under the jacket
  RMP(["#9c6a42", "#6b4230", "#3b221f", "#3b221f"]), // boots (hero_leather)
  RMP(["#b8a58a", "#9c6a42", "#6b4230", "#3b221f"]), // hand wraps: tan cloth, not white
  RMP(["#9c6a42", "#6b4230", "#3b221f", "#3b221f"]), // satchel
  RMP(["#fff08a", "#ffc934", "#e08a14", "#8a4410"]), // gold trim (ichor)
  RMP(["#9c6a42", "#9c6a42", "#6b4230", "#3b221f"]), // strap: lighter than the satchel so it shows on the jacket
];
// the rim colour for a pixel already on its ramp's lightest step (by material)
const RIM = Object.fromEntries(Object.entries({ [MT.hair]: "#4a4166", [MT.jacket]: "#b5b4d0", [MT.pants]: "#766c98", [MT.boots]: "#b8a58a", [MT.leather]: "#b8a58a", [MT.strap]: "#b8a58a" }).map(([k, v]) => [k, hex(v) >>> 0]));
// plates and joints: lit to dark
const SHELL = [PAL.A, PAL.B, PAL.C, PAL.D], CORE = [PAL.E, PAL.F, PAL.G, PAL.G];
const DEG = Math.PI / 180, W0 = 24, H0 = 38;
let SC = 1;

// ---- vectors and turns
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const len = (a) => Math.hypot(a[0], a[1], a[2]);
const unit = (a) => mul(a, 1 / (len(a) || 1e-6));
const rotY = (t) => { const c = Math.cos(t), s = Math.sin(t); return [c, 0, s, 0, 1, 0, -s, 0, c]; };
const rotZ = (t) => { const c = Math.cos(t), s = Math.sin(t); return [c, -s, 0, s, c, 0, 0, 0, 1]; };
const mm = (A, B) => { const o = new Array(9); for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) o[r * 3 + c] = A[r * 3] * B[c] + A[r * 3 + 1] * B[3 + c] + A[r * 3 + 2] * B[6 + c]; return o; };
const mv = (M, v) => [M[0] * v[0] + M[1] * v[1] + M[2] * v[2], M[3] * v[0] + M[4] * v[1] + M[5] * v[2], M[6] * v[0] + M[7] * v[1] + M[8] * v[2]];
const tv = (M, v) => [M[0] * v[0] + M[3] * v[1] + M[6] * v[2], M[1] * v[0] + M[4] * v[1] + M[7] * v[2], M[2] * v[0] + M[5] * v[1] + M[8] * v[2]];
const clamp01 = (v) => Math.max(0, Math.min(1, v));

// ---- the body's measurements, in pixels
const M = {
  pelvis: 19.7, spine1: 2.8, spine2: 4.6, shoulderUp: 2.5, shoulderOut: 5.9, neckUp: 4.0, headUp: 3.1,
  hipDown: 1.1, hipOut: 2.8, thigh: 8.6, shin: 8.3, upper: 7.6, fore: 7.4, turn: 36 * DEG,
};
const MBASE = { ...M };
/** Scale the whole figure (and every pose, which stays in the stock 38 px units). */
export function setScale(s) { SC = s; for (const k of Object.keys(MBASE)) if (k !== "turn") M[k] = MBASE[k] * s; CACHE.clear(); REST_FRAMES = solve({}).B; }
export const getScale = () => SC;
/** Standing easy, in screen terms: hands and feet are where they should end up, y negative is up. */
export const STAND = { lean: 0, crouch: 0, yaw: 0, fx: -3, fy: -15, bx: 5, by: -15, ffx: -2, ffy: -4, fbx: 3, fby: -4 };

// ---- solving a pose: from where the hands and feet should be, to every joint
function ik(a, target, L1, L2, pole) {
  let to = sub(target, a), d = len(to);
  const reach = L1 + L2 - 0.02;
  if (d > reach) { to = mul(to, reach / d); d = reach; }
  const u = unit(to), along = (L1 * L1 - L2 * L2 + d * d) / (2 * d), h = Math.sqrt(Math.max(0, L1 * L1 - along * along));
  let v = sub(pole, mul(u, dot(pole, u)));
  v = len(v) < 1e-4 ? unit(cross(u, [0, 0, 1])) : unit(v);
  return { joint: add(a, add(mul(u, along), mul(v, h))), end: add(a, to), u, v };
}
function frame(t, R) {
  return { t, R };
}
// a frame along a bone: its local x runs down the bone
function boneFrame(a, b, pole) {
  const x = unit(sub(b, a));
  let y = sub(pole, mul(x, dot(pole, x)));
  y = len(y) < 1e-4 ? unit(cross(x, [0, 0, 1])) : unit(y);
  const z = cross(x, y);
  return frame(a, [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]);
}
const weaponOf = (name) => WEAPONS[name];

function solve(pose) {
  const q = { ...STAND, ...pose }; for (const k of ["fx","fy","fz","bx","by","bz","ffx","ffy","fbx","fby","fzz","bzz","crouch","lean"]) if (q[k] !== undefined) q[k] *= SC;
  const lean = q.lean, W = q.weapon && weaponOf(q.weapon), OW = q.offWeapon && weaponOf(q.offWeapon);
  const sa = q.sa ?? 0, wl = q.wl ?? 1, axisZ = Math.sqrt(Math.max(0, 1 - wl * wl)) * (q.wz ?? 1);
  const axis = [Math.cos(sa) * wl, -Math.sin(sa) * wl, axisZ], side = [-Math.sin(sa), -Math.cos(sa), 0];
  const two = !!(q.two && W), nearZ = q.fz ?? (two ? 3 : 4.5) * SC;
  // how the chest is turned follows the hands: a hand driving forward brings its shoulder round; one drawn back opens him up
  const fwd = (q.fx - STAND.fx * SC) / (24 * SC), farFwd = two ? 0 : (q.bx - STAND.bx * SC) / (22 * SC);
  let turn = M.turn + (fwd >= 0 ? -44 * DEG * Math.min(1, fwd) : 28 * DEG * Math.min(1, -fwd * 1.8));
  turn += (farFwd > 0 ? 34 * DEG * Math.min(1, farFwd) : 0) + (q.twist ?? 0) * 4 * DEG;
  if (q.turn !== undefined) turn = q.turn;
  const hipTurn = q.hipTurn ?? (M.turn + (turn - M.turn) * 0.45), tilt = Math.atan2(lean, 13 * SC);
  const Rp = mm(rotZ(-tilt * 0.25), rotY(-hipTurn)), Rc = mm(rotZ(-tilt), rotY(-turn));
  // feet first: the pelvis sinks if that's what it takes for both legs to reach them
  const ankleN = [q.ffx, -q.ffy - 1.8 * SC, q.fzz ?? 2.4 * SC], ankleF = [q.fbx, -q.fby - 1.8 * SC, q.bzz ?? -2.4 * SC];
  let pelvis = [lean * 0.2, M.pelvis - q.crouch, 0];
  const hipAt = (s) => add(pelvis, mv(Rp, [0, -M.hipDown, s * M.hipOut]));
  const maxLeg = (M.thigh + M.shin) * 0.995;
  for (const [s, a] of [[1, ankleN], [-1, ankleF]]) {
    const h = hipAt(s), dx = h[0] - a[0], dz = h[2] - a[2], flat = dx * dx + dz * dz;
    if (flat < maxLeg * maxLeg) {
      const top = a[1] + Math.sqrt(maxLeg * maxLeg - flat);
      if (h[1] > top) pelvis = [pelvis[0], pelvis[1] - (h[1] - top), pelvis[2]];
    }
  }
  const waist = add(pelvis, [Math.sin(tilt * 0.45) * M.spine1, Math.cos(tilt * 0.45) * M.spine1, 0]);
  const chest = add(waist, [Math.sin(tilt) * M.spine2, Math.cos(tilt) * M.spine2, 0]);
  const neck = add(chest, mv(Rc, [0, M.neckUp, 0]));
  // the head keeps looking where he's going: it takes only part of the lean and part of the turn
  const headTurn = M.turn * 0.9 + (turn - M.turn) * 0.35, nod = tilt * 0.35 + (q.hy ?? 0) * 7 * DEG, roll = (q.hx ?? 0) * 7 * DEG;
  const Rh = mm(rotZ(-nod - roll), rotY(-headTurn));
  const head = add(neck, mv(Rh, [0.15, M.headUp, 0]));
  // the arms: shoulders reach a little towards a far hand
  const pick = (s, target) => {
    const base = add(chest, mv(Rc, [0, M.shoulderUp, s * M.shoulderOut])), to = sub(target, base), d = len(to);
    return add(base, mul(unit(to), Math.min(1.8 * SC, Math.max(0, d - 11 * SC) * 0.35)));
  };
  const nearT = [q.fx, -q.fy, nearZ];
  const farT = two ? [q.fx + axis[0] * W.two, -q.fy + axis[1] * W.two, nearZ + axis[2] * W.two] : [q.bx, -q.by, q.bz ?? (q.armsFront ? 5.5 : -4.5) * SC];
  const sN = pick(1, nearT), sF = pick(-1, farT);
  const pole = (s, T, shoulder, hold) => {
    // elbows hang down and back; overhead they go out and forward
    const up = clamp01((T[1] - shoulder[1] + 2 * SC) / (10 * SC));
    const base = [-0.55 + up * 1.1, -1 + up * 0.9, s * (0.45 + up * 0.5)];
    if (!hold) return base;
    // holding something, the forearm wants to meet the handle side on: try round the circle, keep the best
    const u = unit(sub(T, shoulder));
    let best = base, score = Infinity;
    for (let i = 0; i < 16; i++) {
      const a = (i / 16) * Math.PI * 2, x = unit(cross(u, [0.3, 1, 0.2])), y = cross(u, x), v = add(mul(x, Math.cos(a)), mul(y, Math.sin(a)));
      const A = ik(shoulder, T, M.upper, M.fore, v), f = unit(sub(A.end, A.joint));
      const cost = Math.abs(dot(f, hold)) * 0.7 + (1 - dot(unit(base), v)) * 0.55;
      if (cost < score) { score = cost; best = v; }
    }
    return best;
  };
  const holdN = W ? (W.across ? side : axis) : null, holdF = two ? (W.across ? side : axis) : OW ? [Math.cos(q.sb ?? Math.PI), -Math.sin(q.sb ?? Math.PI), 0] : null;
  const armN = ik(sN, nearT, M.upper, M.fore, pole(1, nearT, sN, holdN)), armF = ik(sF, farT, M.upper, M.fore, pole(-1, farT, sF, holdF));
  // the legs: knees forward, a little out
  const kneePole = (s) => mv(Rp, [1, 0, s * 0.35]);
  const hipN = hipAt(1), hipF = hipAt(-1);
  const legN = ik(hipN, ankleN, M.thigh, M.shin, kneePole(1)), legF = ik(hipF, ankleF, M.thigh, M.shin, kneePole(-1));
  const footDir = (s) => { const t = hipTurn * 0.6 + s * 8 * DEG; return [Math.cos(t), 0, Math.sin(t)]; };
  const B = {
    pelvis: frame(pelvis, Rp), waist: frame(waist, mm(rotZ(-tilt * 0.6), rotY(-(turn + hipTurn) / 2))), chest: frame(chest, Rc), head: frame(head, Rh), neck: frame(neck, Rh),
    upperN: boneFrame(sN, armN.joint, armN.v), foreN: boneFrame(armN.joint, armN.end, armN.v), upperF: boneFrame(sF, armF.joint, armF.v), foreF: boneFrame(armF.joint, armF.end, armF.v),
    thighN: boneFrame(hipN, legN.joint, legN.v), shinN: boneFrame(legN.joint, legN.end, legN.v), thighF: boneFrame(hipF, legF.joint, legF.v), shinF: boneFrame(legF.joint, legF.end, legF.v),
  };
  B.footN = frame(legN.end, mm(rotY(-Math.atan2(footDir(1)[2], footDir(1)[0])), rotZ(q.toeF ? -55 * DEG : 0)));
  B.footF = frame(legF.end, mm(rotY(-Math.atan2(footDir(-1)[2], footDir(-1)[0])), rotZ(q.toeB ? -55 * DEG : 0)));
  return { B, W, OW, q, axis, side, armN, armF, legN, legF, sN, sF, hipN, hipF, turn };
}

// ---- drawing: every part goes through one depth buffer
const BW = 300, BH = 240, OX = 150, OY = 180; // the scratch grid, big enough for a raised scythe; feet at (OX, OY)
const Zb = new Float32Array(BW * BH), Tone = new Float32Array(BW * BH), Part = new Int8Array(BW * BH), Mat = new Int8Array(BW * BH), Fr = new Int8Array(BW * BH), LX = new Float32Array(BW * BH), LY = new Float32Array(BW * BH), Col = new Uint32Array(BW * BH);
const touched = [];
const LIGHT = unit([-0.55, 0.72, 0.5]);
let clipBody = false, clipWeapon = false, curFrameIndex = 0, curDim = 0, onlyPart = 0, partMask = null;
const FRAME_IDS = ["pelvis", "waist", "chest", "head", "neck", "upperN", "foreN", "upperF", "foreF", "thighN", "shinN", "thighF", "shinF", "footN", "footF"];
function plot(i, z, tone, part, mat, wx, wy, color) {
  if (onlyPart && part !== onlyPart) return;
  if (partMask && !partMask.has(part)) return;
  if (Part[i] === 0) touched.push(i);
  else if (z <= Zb[i]) return;
  Zb[i] = z;
  Tone[i] = tone;
  Part[i] = part;
  Mat[i] = mat;
  Fr[i] = curFrameIndex;
  LX[i] = wx;
  LY[i] = wy;
  Col[i] = color;
}
function sphere(c, r, part, mat) {
  r *= SC;
  const x0 = Math.floor(c[0] - r), x1 = Math.ceil(c[0] + r), y0 = Math.floor(c[1] - r), y1 = Math.ceil(c[1] + r);
  for (let wy = y0; wy <= y1; wy++)
    for (let wx = x0; wx <= x1; wx++) {
      const dx = wx - c[0], dy = wy - c[1], d2 = dx * dx + dy * dy;
      if (d2 > r * r || (clipBody && wy < 1.5)) continue;
      const dz = Math.sqrt(r * r - d2), n = [dx / r, dy / r, dz / r], i = (OY - wy) * BW + (OX + wx);
      plot(i, c[2] + dz, dot(n, LIGHT), part, mat, wx, wy, 0);
    }
}
function sweep(a, b, ra, rb, part, mat, bulge = 0) {
  const n = Math.max(2, Math.ceil(len(sub(b, a)) / 0.4));
  for (let k = 0; k <= n; k++) {
    const u = k / n;
    sphere(add(a, mul(sub(b, a), u)), ra + (rb - ra) * u + bulge * Math.sin(u * Math.PI), part, mat);
  }
}
// an ellipsoid with radii r along the axes of frame R, seen along z
function ellipsoid(c, R, r, part, mat) {
  r = r.map((v) => v * SC);
  const big = Math.max(r[0], r[1], r[2]), x0 = Math.floor(c[0] - big), x1 = Math.ceil(c[0] + big), y0 = Math.floor(c[1] - big), y1 = Math.ceil(c[1] + big);
  const Rt = [R[0], R[3], R[6], R[1], R[4], R[7], R[2], R[5], R[8]], D = [1 / (r[0] * r[0]), 1 / (r[1] * r[1]), 1 / (r[2] * r[2])];
  // A = R diag(D) R^T
  const A = new Array(9);
  for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) A[i * 3 + j] = R[i * 3] * D[0] * R[j * 3] + R[i * 3 + 1] * D[1] * R[j * 3 + 1] + R[i * 3 + 2] * D[2] * R[j * 3 + 2];
  void Rt;
  for (let wy = y0; wy <= y1; wy++)
    for (let wx = x0; wx <= x1; wx++) {
      if (clipBody && wy < 1.5) continue;
      const dx = wx - c[0], dy = wy - c[1];
      const qa = A[8], qb = 2 * (A[2] * dx + A[5] * dy), qc = A[0] * dx * dx + 2 * A[1] * dx * dy + A[4] * dy * dy - 1, disc = qb * qb - 4 * qa * qc;
      if (disc < 0) continue;
      const dz = (-qb + Math.sqrt(disc)) / (2 * qa);
      const n = unit([A[0] * dx + A[1] * dy + A[2] * dz, A[3] * dx + A[4] * dy + A[5] * dz, A[6] * dx + A[7] * dy + A[8] * dz]);
      plot((OY - wy) * BW + (OX + wx), c[2] + dz, dot(n, LIGHT), part, mat, wx, wy, 0);
    }
}
// parts: each has its own number, so edges between them can be seen
const PART = { pelvis: 1, waist: 2, chest: 3, neck: 4, head: 5, face: 6, upperN: 7, elbowN: 8, foreN: 9, handN: 10, upperF: 11, elbowF: 12, foreF: 13, handF: 14, thighN: 15, kneeN: 16, shinN: 17, footN: 18, thighF: 19, kneeF: 20, shinF: 21, footF: 22, weapon: 23, offWeapon: 24, satchel: 25, strap: 26 };
const useFrame = (name) => { curFrameIndex = FRAME_IDS.indexOf(name); };

// ---- Morcant's body: the stock bones, dressed. Offsets are in stock units (x SC), radii are scaled inside sphere/ellipsoid.
// Head frame: x forward (the face), y up, z his near side. Chest frame the same. Pelvis frame the same.
const EYES = [[2.75, 0.2, 0.95]];
function sweepM(a, b, ra, rb, part, matOf, bulge = 0) {
  const n = Math.max(2, Math.ceil(len(sub(b, a)) / 0.4));
  for (let k = 0; k <= n; k++) { const u = k / n; sphere(add(a, mul(sub(b, a), u)), ra + (rb - ra) * u + bulge * Math.sin(u * Math.PI), part, matOf(u)); }
}
const at = (f, v) => add(f.t, mv(f.R, v.map((c) => c * SC)));
function drawBody(S) {
  const { B, armN, armF, legN, legF, sN, sF, hipN, hipF, turn } = S, F_ = (name) => B[name];
  const P = F_("pelvis"), Cc = F_("chest"), Hd = F_("head");
  // secondary motion from the pose (Day 02 B): `coat` 0..1 lifts the coat tail (air), `hair` 0..1 lifts the hair (air)
  const coat = S.q.coat ?? 0, hairLift = S.q.hair ?? 0, coatX = S.q.coatX ?? 0, hairX = S.q.hairX ?? 0, sx = S.q.sx ?? 0, sy = S.q.sy ?? 0;
  // ---- hips: trousers, the jacket's hem over them with a gold edge, a short coat tail behind, the satchel on the near hip
  useFrame("pelvis");
  ellipsoid(at(P, [0, -0.2, 0]), P.R, [2.9, 2.6, 4.2], PART.pelvis, MT.pants);
  ellipsoid(at(P, [0.2, 1.5, 0]), P.R, [3.3, 2.5, 4.6], PART.pelvis, MT.jacket);
  sweepM(at(P, [-1.6, 0.6, 0]), at(P, [-3.6 - 1.4 * coat - coatX, -4.6 + 4.4 * coat, 0]), 2.6, 1.3, PART.pelvis, () => MT.jacket);
  // the far tail of the split coat (Night 02): longer, a beat behind the near one, so the tails read as two and flap apart
  sweepM(at(P, [-1.4, 0.4, -1.6]), at(P, [-4.6 - 1.9 * coat - coatX * 1.2, -5.6 + 5.6 * coat, -1.8]), 2.3, 1.0, PART.pelvis, () => MT.jacket);
  sweepM(at(P, [3.0, -0.75, 3.2]), at(P, [-2.2, -0.75, 4.1]), 0.5, 0.5, PART.pelvis, () => MT.gold);
  // (set back on the hip, behind where the near hand hangs, so the two read apart: GG, Day 02)
  ellipsoid(at(P, [-4.1 + sx, -0.4 + sy, 3.3]), P.R, [2.4, 2.4, 1.6], PART.satchel, MT.leather);
  ellipsoid(at(P, [-4.1 + sx, 1.0 + sy * 0.6, 3.7]), P.R, [2.6, 1.0, 1.4], PART.satchel, MT.leather);
  sphere(at(P, [-2.9 + sx, 0.2 + sy, 4.9]), 0.55, PART.satchel, MT.gold);
  // ---- torso
  useFrame("waist");
  sweep(P.t, Cc.t, 3, 3.3, PART.waist, MT.jacket);
  useFrame("chest");
  ellipsoid(at(Cc, [0.2, 0.9, 0]), Cc.R, [3.4, 4.2, 5.5], PART.chest, MT.jacket);
  // a point on the chest's surface, pushed out a little so what's drawn there wins the depth test
  const onChest = (y, z, out = 1.1) => {
    const x = 3.4 * Math.sqrt(Math.max(0.02, 1 - ((y) / 4.2) ** 2 - (z / 5.5) ** 2));
    return at(Cc, [0.2 + x * out, 0.9 + y * out, z * out]);
  };
  // gold: the jacket's front edge, down the middle of the chest
  for (let y = 3.4; y >= -3.4; y -= 0.35) sphere(onChest(y, 1.2, 1.06), 0.55, PART.chest, MT.gold);
  // the strap: from over the far shoulder, diagonally across the chest, down to the satchel on the near hip
  const strap = [];
  for (let s = 0; s <= 1.0001; s += 0.08) strap.push(onChest(3.9 - s * 7.6, -3.4 + s * 7.4, 1.12));
  for (let i = 1; i < strap.length; i++) sweepM(strap[i - 1], strap[i], 0.7, 0.7, PART.strap, () => MT.strap);
  sweepM(strap[strap.length - 1], at(P, [-3.4, 1.6, 4.2]), 0.7, 0.7, PART.strap, () => MT.strap);
  // ---- neck and head: the hair cap sits back on the skull so the face shows; tufts stand off the crown and nape
  useFrame("neck");
  sweep(F_("neck").t, at(Hd, [0, 1.6, 0]), 1.25, 1.15, PART.neck, MT.skin);
  useFrame("head");
  ellipsoid(at(Hd, [-0.7, 0.55, -0.1]), Hd.R, [2.85, 3.0, 2.8], PART.head, MT.hair);
  ellipsoid(at(Hd, [1.0, -0.55, 0.15]), Hd.R, [2.5, 2.75, 2.45], PART.face, MT.skin);
  // a messy mop swept back: locks off the crown, the back and the nape, one over the near ear, a short fringe on the brow
  const tufts = [
    [[-1.0, 2.4, 0.3], [-4.4, 3.4, 0.8]], [[-2.2, 1.4, -0.4], [-5.2, 1.4, -0.8]], [[-2.4, 0.0, 0.6], [-4.6, -1.6, 0.9]],
    [[0.6, 2.9, 0.4], [2.6, 3.9, 0.8]], [[-0.2, 3.0, -0.4], [-2.6, 4.5, -0.6]], [[-0.6, 1.8, 2.3], [-2.2, 0.4, 3.3]],
    [[-1.6, 2.8, 1.2], [-3.8, 4.4, 1.6]],
    [[1.6, 2.6, 0.8], [3.2, 1.6, 1.4]],
    // shaggier (GG, Day 02): locks drooping at the nape and over the near ear, a back spike, a far crown tuft
    [[-1.8, 0.8, 1.6], [-3.8, -1.8, 2.4]], [[0.0, 2.0, 2.2], [0.6, -0.2, 3.0]], [[-2.8, 2.0, 0.0], [-5.8, 2.8, 0.2]],
    [[0.8, 3.0, -1.0], [2.2, 4.6, -1.4]], [[-3.0, -0.6, -0.6], [-4.6, -2.8, -0.9]],
    [[-0.4, 3.0, 0.8], [-2.0, 5.0, 1.2]], [[0.6, 3.1, 0.2], [1.0, 4.8, 0.0]],
  ];
  // in the air the locks stream up and back (hairLift): the tips rise, the drooping ones most
  // hairX streams the tips back (the drooping ones most); a negative hair presses them down (rising fast)
  const lift = (p0, p1) => [p1[0] - 0.8 * hairLift - hairX * (0.6 + Math.max(0, p0[1] - p1[1]) * 0.5), p1[1] + hairLift * (1.2 + Math.max(0, p0[1] - p1[1]) * 0.9), p1[2]];
  tufts.forEach(([p0, p1], i) => sweepM(at(Hd, p0), at(Hd, lift(p0, p1)), i % 3 === 0 ? 1.15 : 1.0, i % 2 ? 0.25 : 0.35, PART.head, () => MT.hair));
  // ---- arms: sleeves, a gold cuff, wrapped forearms and hands
  const arm = (far, A, sh, up, el, fo, ha, nameU, nameF) => {
    curDim = far ? 1 : 0;
    useFrame(nameU);
    sphere(sh, 2.5, up, MT.jacket);
    sweep(sh, A.joint, 2.1, 1.6, up, MT.jacket);
    sphere(A.joint, 1.45, el, MT.jacket);
    useFrame(nameF);
    sweepM(A.joint, A.end, 1.6, 1.15, fo, (u) => (u < 0.42 ? MT.jacket : u < 0.55 ? MT.gold : MT.wrap), 0.15);
    sphere(A.end, 1.6, ha, MT.wrap);
    curDim = 0;
  };
  arm(false, armN, sN, PART.upperN, PART.elbowN, PART.foreN, PART.handN, "upperN", "foreN");
  arm(true, armF, sF, PART.upperF, PART.elbowF, PART.foreF, PART.handF, "upperF", "foreF");
  // ---- legs: trousers into brown boots
  const leg = (far, L, hip, th, kn, sh, fo, nameT, nameS, nameFt) => {
    useFrame(nameT);
    // slimmer than the stock fighter's legs: he's a lanky youngest son, not a brawler
    sweep(hip, L.joint, 2.7, 1.85, th, MT.pants);
    sphere(L.joint, 1.65, kn, MT.pants);
    useFrame(nameS);
    sweepM(L.joint, L.end, 1.85, 1.4, sh, (u) => (u < 0.38 ? MT.pants : MT.boots), 0.3);
    useFrame(nameFt);
    const R = F_(nameFt).R, a = F_(nameFt).t;
    sweepM(add(a, mv(R, [-1.5 * SC, -0.6 * SC, 0])), add(a, mv(R, [4.6 * SC, -1.1 * SC, 0])), 1.7, 1.25, fo, () => MT.boots);
  };
  leg(false, legN, hipN, PART.thighN, PART.kneeN, PART.shinN, PART.footN, "thighN", "shinN", "footN");
  leg(true, legF, hipF, PART.thighF, PART.kneeF, PART.shinF, PART.footF, "thighF", "shinF", "footF");
  void turn;
}

// ---- what they hold: drawn along the handle from the fist, through the same depth buffer
function along(H, axis, side, part) {
  const n = cross(axis, side);
  const T = (i, k, c, lift = 0) => {
    i *= SC; k *= SC; lift *= SC;
    const x = H[0] + axis[0] * i + side[0] * k + n[0] * lift, y = H[1] + axis[1] * i + side[1] * k + n[1] * lift, z = H[2] + axis[2] * i + side[2] * k + n[2] * lift;
    const wx = Math.round(x), wy = Math.round(y);
    if (clipWeapon && wy < 0) return;
    const idx = (OY - wy) * BW + (OX + wx);
    if (idx < 0 || idx >= BW * BH) return;
    curFrameIndex = -1;
    plot(idx, z + 0.05, 2, part, 2, wx, wy, c);
  };
  T.at = (i, k) => { i *= SC; k *= SC; return [H[0] + axis[0] * i + side[0] * k, H[1] + axis[1] * i + side[1] * k, H[2] + axis[2] * i + side[2] * k]; };
  return T;
}
const STEEL = Object.fromEntries(Object.entries({ hi: "#f8f2e0", a: "#b5b4d0", b: "#766c98", d: "#4a4166", gold: "#ffc934", goldD: "#e08a14", grip: "#6b4230", gripD: "#3b221f", gem: "#e0314a", wood: "#9c6a42", woodD: "#6b4230", dark: "#3a3448", darkD: "#262033", olive: "#58663f", oliveA: "#7d8c58", oliveD: "#3a4529" }).map(([k, v]) => [k, hex(v) >>> 0]));
function blade(T, from, length, w) {
  for (let i = from; i <= from + length + 0.01; i += 0.4) {
    const r = i - from, wd = r > length - 5 ? Math.max(0, ((length - r) / 5) * w) : w;
    for (let k = -wd; k <= wd + 0.01; k += 0.4) T(i, k, k < -w * 0.4 ? STEEL.hi : k > w * 0.4 ? STEEL.d : STEEL.a);
  }
}
const haft = (T, from, to, a, d, r = 0.8) => {
  for (let i = from; i <= to; i += 0.4) for (let k = -r; k <= r + 0.01; k += 0.4) T(i, k, k > 0.1 ? d : a);
};
// Run 03 A4: weapon tier 4 = the BIG weapon sprite (sword: longer, wider blade; bow: larger recurve; daggers: curved blades). The exporter
// (tools/hero_art/export_hero.mjs) renders every drawing a second time with this switch on and keeps only the weapon pixels as the tier-4 mask sheet.
let TIER4 = false;
export function setWeaponTier4(on) { TIER4 = !!on; }
const BOW_HALF = 14; // stock units from the grip to each bow tip (Night 02 A5)
const bowHalf = () => (TIER4 ? 19 : BOW_HALF);
export const WEAPONS = {
  // the fist is at i = 0; `two` is where the other hand goes; `across`: the handle lies across the weapon's length
  sword: { two: -4.4, draw(T, q) {
    const end = q.two ? -5.6 : -2.2;
    haft(T, end, 2.2, STEEL.grip, STEEL.gripD, 0.7);
    for (let k = -1.2; k <= 1.2; k += 0.4) T(end - 0.4, k, STEEL.gold);
    const gw = TIER4 ? 4.6 : 3.4, ge = TIER4 ? 3.8 : 2.6;
    for (let k = -gw; k <= gw; k += 0.4) (T(2.4, k, Math.abs(k) > ge ? STEEL.goldD : STEEL.gold), T(2.8, k, STEEL.goldD));
    T(2.6, 0, STEEL.gem);
    if (TIER4) {
      blade(T, 3.0, 25, 2.2);
      for (let i = 5; i <= 21; i += 0.4) T(i, 0, STEEL.b); // the fuller
    } else blade(T, 3.0, 17, 1.6);
  } },
  greatsword: { two: -4.8, draw(T) {
    haft(T, -7.2, 2.2, STEEL.grip, STEEL.gripD);
    for (let k = -1.8; k <= 1.8; k += 0.4) T(-7.6, k, STEEL.gold);
    for (let k = -6.6; k <= 6.6; k += 0.4) (T(2.6, k, Math.abs(k) > 5.6 ? STEEL.goldD : STEEL.gold), T(3, k, STEEL.goldD));
    blade(T, 3.2, 31, 3);
    for (let i = 4; i <= 28; i += 0.4) T(i, 0, STEEL.b);
  } },
  dagger: { draw(T) {
    haft(T, -2.4, 1.8, STEEL.grip, STEEL.gripD);
    for (let k = -2.6; k <= 2.6; k += 0.4) T(2.2, k, STEEL.goldD);
    if (TIER4) {
      // curved blades: a sickle bend toward the tip, 14 long, a hooked point
      const len = 14, w0 = 1.7;
      for (let i = 2.6; i <= 2.6 + len + 0.01; i += 0.4) {
        const u = (i - 2.6) / len, bend = 3.4 * u * u, wd = u > 0.62 ? Math.max(0, ((1 - u) / 0.38) * w0) : w0;
        for (let k = -wd; k <= wd + 0.01; k += 0.4) T(i, k + bend, k < -wd * 0.4 ? STEEL.hi : k > wd * 0.4 ? STEEL.d : STEEL.a);
      }
    } else blade(T, 2.6, 10, 1.3);
  } },
  spear: { two: -12, draw(T) {
    haft(T, -18, 36, STEEL.wood, STEEL.woodD, 0.5);
    blade(T, 36, 11, 2);
    for (let k = -2.4; k <= 2.4; k += 0.4) T(36, k, STEEL.goldD);
  } },
  hammer: { two: -7, draw(T) {
    for (const lift of [-0.8, 0, 0.8]) for (let i = -10; i <= 18; i += 0.4) for (let k = -0.8; k <= 0.81; k += 0.4) T(i, k, k > 0.1 ? STEEL.woodD : STEEL.wood, lift);
    // the head is a block: its two faces, and the steel between them
    for (let i = 18; i <= 28; i += 0.4) for (let k = -9; k <= 9; k += 0.4) {
      const face = Math.abs(k) > 7.4 ? (k < 0 ? STEEL.a : STEEL.d) : i < 20 ? STEEL.hi : i > 26.4 ? STEEL.d : Math.abs(k) < 2 ? STEEL.gold : STEEL.b;
      T(i, k, face, 4.5);
      T(i, k, face, -4.5);
      if (i < 18.4 || i > 27.6 || Math.abs(k) > 8.6) for (let l = -4; l <= 4; l += 0.4) T(i, k, k < 0 ? STEEL.a : i > 27.6 ? STEEL.d : STEEL.b, l);
    }
  } },
  scythe: { two: -11, draw(T) {
    haft(T, -16, 31, STEEL.dark, STEEL.darkD, 0.5);
    for (let j = 0; j <= 28; j += 0.4) {
      const u = j / 28, w = 3.2 * (1 - u) + 0.3, b = 31.5 - u * u * 12;
      for (let k = -w; k <= w; k += 0.4) T(b + k, j + 0.8, k > w * 0.3 ? STEEL.hi : k < -w * 0.4 ? STEEL.d : STEEL.b);
    }
  } },
  claw: { draw(T) {
    for (const q0 of [-2.4, 0, 2.4])
      for (let i = 2; i <= 9.5; i += 0.4) {
        const u = (i - 2) / 7.5, k = q0 + u * u * 1.8;
        T(i, k, u > 0.55 ? STEEL.hi : STEEL.a);
        if (u < 0.6) T(i, k + 0.8, STEEL.d);
      }
  } },
  bow: { across: true, draw(T, q, off) {
    // Night 02 A5: the limbs were 17 stock units each side of the grip (a 42 px bow next to a 48 px hero); now 14 (about 35 px), the belly a little flatter
    const half = bowHalf(), belly = TIER4 ? 8.6 : 5.2;
    for (let u = -1; u <= 1.001; u += 0.025) {
      const k = u * half, i = belly * (1 - u * u) - 1 + (TIER4 ? 2.4 * u * u * u * u : 0); // tier 4: a deeper belly and tips that flick forward (recurve)
      T(i, k, Math.abs(u) > 0.85 ? STEEL.goldD : STEEL.wood);
      T(i + 0.8, k, STEEL.woodD);
    }
    const tipI = TIER4 ? 1.4 : -1, tipA = T.at(tipI, -half), tipB = T.at(tipI, half), mid = q.pull ? off : T.at(-1, 0);
    const line = (A, B, c) => {
      const n = Math.max(2, Math.ceil(len(sub(B, A)) / 0.4)), Z = STEEL.a;
      for (let k = 0; k <= n; k++) {
        const P = add(A, mul(sub(B, A), k / n)), wx = Math.round(P[0]), wy = Math.round(P[1]), idx = (OY - wy) * BW + (OX + wx);
        curFrameIndex = -1;
        plot(idx, P[2] + 0.05, 2, PART.weapon, 2, wx, wy, c ?? Z);
      }
    };
    line(tipA, mid);
    line(tipB, mid);
    if (q.nocked) {
      const nock = mid, tip = T.at(13, 0);
      line(nock, tip, STEEL.wood);
      for (let i = 9; i <= 13; i += 0.4) for (let k = -(13 - i) * 0.45; k <= (13 - i) * 0.45; k += 0.4) T(i, k, STEEL.hi);
    }
  } },
  pistol: { across: true, draw(T) {
    for (let i = -1; i <= 9.5; i += 0.4) for (let k = -4.2; k <= -2.4; k += 0.4) T(i, k, k < -3.6 ? STEEL.a : k > -2.9 ? STEEL.d : STEEL.b);
    for (let i = -1.2; i <= 1.2; i += 0.4) for (let k = -2.4; k <= 2.4; k += 0.4) T(i, k, STEEL.gripD);
    T(9, -4.6, STEEL.hi);
  } },
  launcher: { two: -9, draw(T) {
    for (let i = -14; i <= 22; i += 0.4) for (let k = -6; k <= -1; k += 0.4) T(i, k, k < -4.8 ? STEEL.oliveA : k > -2.2 ? STEEL.oliveD : Math.abs(i - 3) < 1.4 ? STEEL.gold : STEEL.olive);
    for (let k = -6.8; k <= -0.2; k += 0.4) (T(22.4, k, STEEL.b), T(-14.4, k, STEEL.d));
  } },
  handle: { draw(T) {
    haft(T, -2.6, 6, STEEL.grip, STEEL.gripD);
    for (let k = -1.6; k <= 1.6; k += 0.4) (T(-3, k, STEEL.gold), T(6.4, k, STEEL.gold));
  } },
};

// ---- flat tones, seams, and one clean ink line
function finish(S, restFrames) {
  const dim = (part) => part >= PART.upperF && part <= PART.handF ? 1 : part >= PART.thighF && part <= PART.footF ? 1 : 0;
  const toneOf = (v, part) => {
    let t = v > 0.8 ? 0 : v > 0.42 ? 1 : v > 0.08 ? 2 : 3;
    t = Math.min(3, t + dim(part));
    return t;
  };
  const tones = new Map();
  for (const i of touched) tones.set(i, toneOf(Tone[i], Part[i]));
  // a lone pixel of a tone, with no neighbour like it on the same part, takes its neighbours' tone
  for (const i of touched) {
    if (Mat[i] === 2) continue;
    const t = tones.get(i), votes = [0, 0, 0, 0];
    let same = false;
    for (const d of [-1, 1, -BW, BW]) {
      const j = i + d;
      if (Part[j] !== Part[i] || !tones.has(j)) continue;
      const u = tones.get(j);
      votes[u]++;
      if (u === t) same = true;
    }
    if (!same && votes.some((v) => v > 0)) tones.set(i, votes.indexOf(Math.max(...votes)));
  }
  for (const i of touched) {
    if (Mat[i] === 2) continue;
    Col[i] = (RAMPS[Mat[i]] ?? (Mat[i] === 1 ? CORE : SHELL))[tones.get(i)];
  }
  // the rim: the silhouette's lit edges (top and left) one ramp step lighter, so he reads on dark rooms (GG, Day 02)
  for (const i of touched) {
    const R = RAMPS[Mat[i]];
    if (!R || (Part[i - 1] !== 0 && Part[i - BW] !== 0)) continue;
    const t = tones.get(i);
    Col[i] = t > 0 ? R[t - 1] : RIM[Mat[i]] ?? R[0];
  }
  // where two parts meet: a soft seam if they touch, ink if one stands in front of the other
  const marks = new Map();
  for (const i of touched) {
    for (const d of [1, BW]) {
      const j = i + d;
      if (Part[j] === 0 || Part[j] === Part[i]) continue;
      const far = Zb[i] < Zb[j] ? i : j, dz = Math.abs(Zb[i] - Zb[j]), steel = Mat[i] === 2 || Mat[j] === 2;
      if (Mat[far] === 2 && dz < 1) continue;
      const ink = steel || dz > 2.2;
      if (ink) marks.set(far, INK);
      else if (!marks.has(far)) marks.set(far, SEAM);
    }
  }
  for (const [i, c] of marks) Col[i] = c;
  // the mark on his chest, when it's facing us
  const { B } = S;
  void MARK;
  for (const e of EYES) {
    const at = add(B.head.t, mv(B.head.R, e.map((v) => v * SC))), i = (OY - Math.round(at[1])) * BW + (OX + Math.round(at[0]));
    if (Part[i] === PART.face && Mat[i] === MT.skin && mv(B.head.R, [0, 0, 1])[2] > -0.2) Col[i] = INK;
  }
  // the outline, and everything into a small list of pixels
  const list = touched.slice(), ring = new Map();
  for (const i of list) for (const d of [-1, 1, -BW, BW]) { const j = i + d; if (Part[j] === 0 && !ring.has(j)) ring.set(j, i); }
  const n = list.length + ring.size, out = { n, xs: new Int16Array(n), ys: new Int16Array(n), color: new Uint32Array(n), src: new Int16Array(n), ink: new Uint8Array(n), part: new Uint8Array(n), x0: 0, y0: 0, x1: 0, y1: 0 };
  const srcFor = (i) => {
    const f = Fr[i];
    if (f < 0 || !restFrames || SC !== 1) return -1;
    const name = FRAME_IDS[f], A = B[name], R0 = restFrames[name], wx = (i % BW) - OX, wy = OY - ((i / BW) | 0), P = [wx, wy, Zb[i]];
    const lp = tv(A.R, sub(P, A.t)), rp = add(R0.t, mv(R0.R, lp)), c = Math.round(rp[0]) + 12, r = 38 - Math.round(rp[1]);
    return c < 0 || r < 0 || c >= W0 || r >= H0 ? -1 : r * W0 + c;
  };
  let k = 0, x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  const push = (i, c, s, isInk, pt = Part[i]) => {
    out.part[k] = pt;
    const x = (i % BW) - OX, y = ((i / BW) | 0) - OY;
    out.xs[k] = x; out.ys[k] = y; out.color[k] = c; out.src[k] = s; out.ink[k] = isInk ? 1 : 0;
    if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
    k++;
  };
  for (const i of list) push(i, Col[i], srcFor(i), Col[i] === INK);
  for (const [j, i] of ring) push(j, INK, srcFor(i), true, Part[i]);
  let zs = 0;
  for (const i of list) zs += Zb[i];
  Object.assign(out, { x0, y0, x1, y1, z: list.length ? zs / list.length : 0, nbody: list.length });
  for (const i of list) Part[i] = 0;
  touched.length = 0;
  return out;
}

const turnAll = (S, a) => {
  // the whole figure turned about the vertical through the feet
  const R = rotY(-a), P = (v) => mv(R, v);
  for (const f of Object.values(S.B)) { f.t = P(f.t); f.R = mm(R, f.R); }
  for (const A of [S.armN, S.armF, S.legN, S.legF]) { A.joint = P(A.joint); A.end = P(A.end); }
  S.sN = P(S.sN); S.sF = P(S.sF); S.hipN = P(S.hipN); S.hipF = P(S.hipF);
  S.axis = P(S.axis); S.side = P(S.side);
};
let REST_FRAMES = null;
function render(pose) {
  const S = solve(pose), q = S.q, whole = (q.yaw ?? 0) + (q.face === -1 ? Math.PI : 0);
  if (whole) turnAll(S, whole);
  const air = (q.y ?? 0) < -0.5;
  clipBody = !air;
  clipWeapon = !air;
  drawBody(S);
  clipBody = false;
  if (S.W) S.W.draw(along(S.armN.end, S.axis, S.side, PART.weapon), q, S.armF.end);
  if (S.OW) {
    const sb = q.sb ?? Math.PI;
    let ax = [Math.cos(sb), -Math.sin(sb), 0], sd = [-Math.sin(sb), -Math.cos(sb), 0];
    if (whole) { const R = rotY(-whole); ax = mv(R, ax); sd = mv(R, sd); }
    S.OW.draw(along(S.armF.end, ax, sd, PART.offWeapon), q, S.armF.end);
  }
  if (q.stow === "sword") drawStow(S);
  else if (q.stow === "bow") drawStowBow(S);
  else if (q.stow === "daggers") drawStowDaggers(S);
  clipWeapon = false;
  return finish(S, REST_FRAMES);
}
// Night 02 (GG: Terraria rule): the weapon is put away when he is not attacking. The sword hangs on his back: the hilt stands
// over the near shoulder behind the head, the blade slants down across the back to the far hip (behind the torso in depth, so
// only the hilt and the blade's edges show). Drawn as the off-hand weapon part (24), in the upper layer.
const SCAB = { tan: hex("#9c6a42") >>> 0, brown: hex("#6b4230") >>> 0, dark: hex("#3b221f") >>> 0, white: hex("#f8f2e0") >>> 0 }; // the scabbard: palette leather (it reads against the dark jacket)
function drawStow(S) {
  const Cc = S.B.chest, g = (v) => at(Cc, v);
  // the pommel stands over the near shoulder, behind the head; the scabbard slants down the back and its tip shows past the hip
  const hilt = g([-3.8, 9.8, 4.8]), tip = g([-9.2, -10.4, -0.5]);
  const ax = unit(sub(tip, hilt)), sd = unit(cross(ax, [0, 0, 1]));
  const T = along(add(hilt, mul(ax, 2.2 * SC)), ax, [sd[0], sd[1], 0], PART.offWeapon);
  clipWeapon = false;
  // pommel, grip, gold cross-guard clear of the scabbard, then the leather scabbard with a gold throat and chape
  for (let k = -0.8; k <= 0.8; k += 0.4) T(-2.6, k, SCAB.white);
  haft(T, -2.2, 1.6, STEEL.grip, STEEL.gripD, 0.8);
  for (let k = -3.4; k <= 3.4; k += 0.4) (T(2.0, k, Math.abs(k) > 2.6 ? STEEL.goldD : STEEL.gold), T(2.4, k, STEEL.goldD));
  for (let i = 2.8; i <= 20.5; i += 0.4) for (let k = -1.05; k <= 1.05; k += 0.4) T(i, k, k > 0.3 ? SCAB.dark : k < -0.4 ? SCAB.tan : SCAB.brown);
  for (let k = -1.25; k <= 1.25; k += 0.4) (T(3.2, k, STEEL.gold), T(3.6, k, STEEL.goldD), T(20.8, k, STEEL.gold), T(21.2, k, STEEL.goldD));
}
// Night 02 A4: the bow is slung across his back (the upper limb stands over the near shoulder behind the head, the lower limb shows past the hip,
// the string a thin steel line on the near side), and the daggers hang at the belt (the near one hilt back on the hip, the other crossed behind
// the small of the back with only its hilt past the coat). Same part (24), same depth buffer as the sword's scabbard.
function drawStowBow(S) {
  const Cc = S.B.chest, g = (v) => at(Cc, v);
  const A = g([-3.4, 11.2, 3.2]), B = g([-7.4, -10.6, 0.6]);
  const ax = unit(sub(B, A)), L = len(sub(B, A)) / SC, back = unit(sub(g([-1, 0, 0]), g([0, 0, 0])));
  const T = along(add(A, mul(ax, 0)), ax, [back[0], back[1], 0], PART.offWeapon);
  clipWeapon = false;
  for (let i = 0; i <= L + 0.01; i += 0.4) {
    const u = (i / L) * 2 - 1, k = 3.6 * (1 - u * u) + 0.2, tip = Math.abs(u) > 0.88;
    T(i, k, tip ? STEEL.goldD : STEEL.wood);
    T(i, k + 0.8, STEEL.woodD);
    T(i, 0, STEEL.a); // the string, straight between the tips
  }
  for (let k = 0; k <= 1.2; k += 0.4) (T(0.4, k, STEEL.gold), T(L - 0.4, k, STEEL.gold));
  for (let k = 1.4; k <= 2.2; k += 0.4) T(L * 0.5, k, STEEL.gripD); // the grip wrap, mid limb
}
function drawStowDaggers(S) {
  const P = S.B.pelvis, g = (v) => at(P, v);
  // near hip: the hilt at the back of the hip (a gold guard, a leather grip) and its sheath slanting forward and down along the thigh
  {
    const hilt = g([-2.6, 1.8, 4.6]), tip = g([2.6, -4.6, 4.2]);
    const ax = unit(sub(tip, hilt)), sd = unit(cross(ax, [0, 0, 1]));
    const T = along(hilt, ax, [sd[0], sd[1], 0], PART.offWeapon);
    clipWeapon = false;
    haft(T, -2.8, 0.8, STEEL.grip, STEEL.gripD, 0.7);
    for (let k = -1.9; k <= 1.9; k += 0.4) (T(1.2, k, STEEL.gold), T(1.6, k, STEEL.goldD));
    for (let i = 2.0; i <= 9.4; i += 0.4) for (let k = -0.9; k <= 0.9; k += 0.4) T(i, k, k > 0.3 ? SCAB.dark : k < -0.3 ? SCAB.tan : SCAB.brown);
    for (let k = -1.0; k <= 1.0; k += 0.4) T(9.6, k, STEEL.gold);
  }
  // the second one crossed behind the small of the back: only its hilt and a little sheath show past the coat, pointing up and back
  {
    const hilt = g([-5.4, 3.0, 0.2]), tip = g([2.0, -2.2, -1.2]);
    const ax = unit(sub(hilt, tip)), sd = unit(cross(ax, [0, 0, 1]));
    const T = along(hilt, ax, [sd[0], sd[1], 0], PART.offWeapon);
    haft(T, -3.0, 1.0, STEEL.grip, STEEL.gripD, 0.7);
    for (let k = -1.9; k <= 1.9; k += 0.4) (T(1.4, k, STEEL.gold), T(1.8, k, STEEL.goldD));
    for (let k = -0.5; k <= 0.5; k += 0.4) T(-3.4, k, SCAB.white);
  }
}
REST_FRAMES = solve({}).B;

export const CACHE = new Map();
const keyOf = (p) => {
  let s = (p.y ?? 0) < -0.5 ? "air," : "";
  for (const k of Object.keys(p).sort()) {
    const v = p[k];
    if (v === undefined || k === "x" || k === "y" || k === "ghost") continue;
    s += k + (typeof v === "number" ? (k === "sa" || k === "sb" || k === "wl" || k === "yaw" || k === "turn" || k === "hipTurn" ? Math.round(v * 40) : Math.round(v * 10)) : v) + ",";
  }
  return s;
};
/** Layers: the legs (trousers, hem, satchel, legs, boots) and the upper body (torso, head, arms, what the hands hold). */
export const LEGS = [1, 15, 16, 17, 18, 19, 20, 21, 22, 25];
export const UPPER = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 23, 24, 26];
/** One layer of a pose: only these parts are drawn, each with its own outline. Not cached. */
export function posedLayer(pose, parts) {
  partMask = new Set(parts);
  try { return render(pose); } finally { partMask = null; }
}
/** How far short of where the pose wants them the hands fall, in px: arms don't stretch. */
export function shortfall(pose) {
  const S = solve(pose), q = S.q, near = len(sub(S.armN.end, [q.fx, -q.fy, S.armN.end[2]])), far = q.two ? 0 : len(sub(S.armF.end, [q.bx, -q.by, S.armF.end[2]]));
  return Math.max(near, far);
}
/** The pixels of a pose: { n, xs, ys, color, src, ink, x0, y0, x1, y1 }, in local space with the feet at (0, 0). */
export function posed(pose) {
  const key = keyOf(pose);
  let r = CACHE.get(key);
  if (!r) {
    if (CACHE.size > 6000) CACHE.clear();
    CACHE.set(key, (r = render(pose)));
  }
  return r;
}

/**
 * The skeleton of a pose, in the same local space as posed(): x right, y down, feet at (0, 0), z toward the viewer, whole
 * figure turned by its yaw. { joints: { name: [x, y, z] }, bones: [[from, to], ...], handles: [name, ...] }: the handles
 * are what a pose moves (hands and feet); everything else is solved from them.
 */
export function skeleton(pose) {
  const S = solve(pose), q = S.q, whole = (q.yaw ?? 0) + (q.face === -1 ? Math.PI : 0);
  if (whole) turnAll(S, whole);
  const { B, armN, armF, legN, legF, sN, sF, hipN, hipF } = S, at = (f, v) => add(f.t, mv(f.R, v));
  const J = {
    pelvis: B.pelvis.t, waist: B.waist.t, chest: B.chest.t, neck: B.neck.t, head: B.head.t, crown: at(B.head, [0, 3.3, 0]),
    shoulderN: sN, elbowN: armN.joint, handN: armN.end, shoulderF: sF, elbowF: armF.joint, handF: armF.end,
    hipN, kneeN: legN.joint, ankleN: legN.end, toeN: at(B.footN, [4.6, -1.1, 0]), hipF, kneeF: legF.joint, ankleF: legF.end, toeF: at(B.footF, [4.6, -1.1, 0]),
  };
  const joints = Object.fromEntries(Object.entries(J).map(([k, v]) => [k, [v[0], -v[1], v[2]]]));
  const bones = [["pelvis", "waist"], ["waist", "chest"], ["chest", "neck"], ["neck", "head"], ["head", "crown"], ["chest", "shoulderN"], ["shoulderN", "elbowN"], ["elbowN", "handN"], ["chest", "shoulderF"], ["shoulderF", "elbowF"], ["elbowF", "handF"], ["pelvis", "hipN"], ["hipN", "kneeN"], ["kneeN", "ankleN"], ["ankleN", "toeN"], ["pelvis", "hipF"], ["hipF", "kneeF"], ["kneeF", "ankleF"], ["ankleF", "toeF"]];
  return { joints, bones, handles: ["handN", "handF", "ankleN", "ankleF"] };
}
/** The figure taken apart: each part drawn alone, with its own outline, and where its middle is. For exploded views. */
export function posedParts(pose) {
  const out = [];
  for (const [name, part] of Object.entries(PART)) {
    onlyPart = part;
    const r = render(pose);
    onlyPart = 0;
    if (!r.n) continue;
    let cx = 0, cy = 0;
    for (let i = 0; i < r.n; i++) { cx += r.xs[i]; cy += r.ys[i]; }
    out.push({ name, part, n: r.n, xs: r.xs, ys: r.ys, color: r.color, cx: cx / r.n, cy: cy / r.n, z: r.z });
  }
  return out;
}

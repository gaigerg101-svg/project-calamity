// The Ichor Golem "The Castoff": a body-plus-parts rig drawn in code, rendered to pixels in Node (Night 02, lane B).
// Everything is a pure function of a POSE (a dictionary of numbers), drawn in whole pixels with master-palette colours,
// alpha 0 or 255: no image is ever scaled or rotated. Poses come from data/anim/boss_golem_<move>.json (the pose tables).
//
// Coordinates: feet at (0, 0), x right, y DOWN (screen), so a point 100 px above the feet is y = -100. The golem faces the
// camera; attack poses are authored toward +x (the right arm) and the game mirrors with flip_h for the other side.
//
// Parts, back to front: legs, pelvis, torso (strap, chest plate, cracks), head, left arm, right arm. Each part builds a mask,
// gets a 1 px ink outline over what is behind it, and is shaded by a fixed light from the upper left: the edge that faces the
// light is the light tone, the edge that turns away is the dark tone, a few deterministic specks give it stone.
import { SHELL, SKIN } from "./golem_pal.mjs";
const NEW = SKIN === "new";

export const CW = 192, CH = 160, AX = 96, AY = 148; // cell size and where the feet land inside it

export const REST = {
  crouch: 0,        // px the body sinks (knees bend out)
  lean: 0,          // px the torso top moves toward +x (negative = back)
  rise: 0,          // px the whole body lifts (breathing)
  kneel: 0,         // 0..1: legs folded, body on its knees
  head: [0, 0],     // head offset from the neck
  look: 0,          // -1 head tilted down, 1 up
  hand_r: [46, -46], hand_l: [-46, -46],   // wrist targets (feet origin)
  fist_r: "closed", fist_l: "closed",       // closed | open | cupped | claw | gone | rock
  fd_r: "d", fd_l: "d",                      // fist direction: d down, f forward, u up
  bend_r: 1, bend_l: 1,                      // which way the elbow bows (1 = down/out)
  eye: 1,           // 0 dark, 1 dim gold, 2 gold, 3 hot
  crack: 0,         // 0 hairlines, 1 faint gold, 2 bright, 3 blaze
  tell_r: 0, tell_l: 0,  // 1 = the fist glows gold (a parryable blow is coming)
  shake: 0,         // px the whole drawing jitters (deterministic per drawing)
  slump: 0,         // 0..1: powered-down droop (head and shoulders sag, arms hang)
  lift_l: 0, lift_r: 0,   // px a foot lifts (the walk)
  step_l: 0, step_r: 0,   // px a foot moves toward +x
};

const LIGHT = [-1, -1];
const hashN = (x, y, s) => { let h = (x * 374761393 + y * 668265263 + s * 2147483647) | 0; h = (h ^ (h >>> 13)) * 1274126177; return ((h ^ (h >>> 16)) >>> 0) / 4294967295; };

class Layer {
  constructor() { this.px = new Uint32Array(CW * CH); this.glow = new Uint32Array(CW * CH); this.part = new Uint8Array(CW * CH); }
}

class Mask {
  constructor() { this.m = new Uint8Array(CW * CH); this.x0 = CW; this.y0 = CH; this.x1 = -1; this.y1 = -1; }
  set(x, y) {
    x = Math.round(x); y = Math.round(y);
    if (x < 0 || y < 0 || x >= CW || y >= CH) return;
    this.m[y * CW + x] = 1;
    if (x < this.x0) this.x0 = x; if (x > this.x1) this.x1 = x; if (y < this.y0) this.y0 = y; if (y > this.y1) this.y1 = y;
  }
  has(x, y) { return x >= 0 && y >= 0 && x < CW && y < CH && this.m[y * CW + x] === 1; }
  ellipse(cx, cy, rx, ry) {
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
      const dx = (x - cx) / (rx + 0.35), dy = (y - cy) / (ry + 0.35);
      if (dx * dx + dy * dy <= 1) this.set(x, y);
    }
    return this;
  }
  rrect(x, y, w, h, r = 3) { // x, y = top-left; corners cut in steps
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const cx = i < r ? r - i : i >= w - r ? i - (w - 1 - r) : 0, cy = j < r ? r - j : j >= h - r ? j - (h - 1 - r) : 0;
      if (cx * cx + cy * cy <= r * r + 0.5) this.set(x + i, y + j);
    }
    return this;
  }
  capsule(x0, y0, x1, y1, r0, r1 = r0) {
    const L = Math.hypot(x1 - x0, y1 - y0) || 1, minx = Math.min(x0, x1) - Math.max(r0, r1) - 1, maxx = Math.max(x0, x1) + Math.max(r0, r1) + 1;
    const miny = Math.min(y0, y1) - Math.max(r0, r1) - 1, maxy = Math.max(y0, y1) + Math.max(r0, r1) + 1;
    for (let y = Math.floor(miny); y <= Math.ceil(maxy); y++) for (let x = Math.floor(minx); x <= Math.ceil(maxx); x++) {
      let t = ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / (L * L); t = Math.max(0, Math.min(1, t));
      const px = x0 + (x1 - x0) * t, py = y0 + (y1 - y0) * t, r = r0 + (r1 - r0) * t;
      if (Math.hypot(x - px, y - py) <= r + 0.3) this.set(x, y);
    }
    return this;
  }
  poly(pts) { // filled polygon, even-odd, pixel centres
    let miny = 1e9, maxy = -1e9;
    for (const p of pts) { miny = Math.min(miny, p[1]); maxy = Math.max(maxy, p[1]); }
    for (let y = Math.floor(miny); y <= Math.ceil(maxy); y++) {
      const xs = [];
      for (let i = 0; i < pts.length; i++) {
        const a = pts[i], b = pts[(i + 1) % pts.length];
        if ((a[1] <= y + 0.5 && b[1] > y + 0.5) || (b[1] <= y + 0.5 && a[1] > y + 0.5)) xs.push(a[0] + ((y + 0.5 - a[1]) / (b[1] - a[1])) * (b[0] - a[0]));
      }
      xs.sort((p, q) => p - q);
      for (let i = 0; i + 1 < xs.length; i += 2) for (let x = Math.round(xs[i]); x < Math.round(xs[i + 1]); x++) this.set(x, y);
    }
    return this;
  }
  sub(o) { for (let i = 0; i < this.m.length; i++) if (o.m[i]) this.m[i] = 0; return this; }
}

/** steps from (x, y) along (dx, dy) until the mask ends (1 = the next pixel is outside), capped at `cap` */
function runOut(mask, x, y, dx, dy, cap = 5) {
  let n = 1;
  while (n < cap && mask.has(x + dx * n, y + dy * n)) n++;
  return n;
}

const toIdx = (x, y) => Math.round(y) * CW + Math.round(x); // always a whole pixel (lean and sink make some coordinates fractional)

/** draw a part: ink outline over the layer, then the shaded fill. style: { base, hi, hi2, lo, speck: [light, dark] | null, band2, id } */
function paint(L, mask, style) {
  const { base, hi, lo } = style;
  // outline: every pixel next to the mask (4-neighbour) that is not in it
  for (let y = Math.max(0, mask.y0 - 1); y <= Math.min(CH - 1, mask.y1 + 1); y++) for (let x = Math.max(0, mask.x0 - 1); x <= Math.min(CW - 1, mask.x1 + 1); x++) {
    if (mask.has(x, y)) continue;
    if (mask.has(x - 1, y) || mask.has(x + 1, y) || mask.has(x, y - 1) || mask.has(x, y + 1)) { L.px[toIdx(x, y)] = SHELL.ink; L.glow[toIdx(x, y)] = 0; L.part[toIdx(x, y)] = style.id ?? 0; }
  }
  for (let y = mask.y0; y <= mask.y1; y++) for (let x = mask.x0; x <= mask.x1; x++) {
    if (!mask.has(x, y)) continue;
    if (style.cel) {
      const cel = style.cel, cap = 24;
      const a = (runOut(mask, x, y, -1, -1, cap) + runOut(mask, x, y, -1, 0, cap) + runOut(mask, x, y, 0, -1, cap) - 3) / 3;
      const b = (runOut(mask, x, y, 1, 1, cap) + runOut(mask, x, y, 1, 0, cap) + runOut(mask, x, y, 0, 1, cap) - 3) / 3;
      const t = a / (a + b + 1e-6);
      let c = t < 0.58 ? cel.light : t < 0.74 ? cel.mid : t < 0.9 ? cel.shade : cel.deep;
      if (cel.dither && t >= 0.58 && t < 0.74 && ((x + y) & 1) === 1) c = cel.dc ?? cel.shade; // new skin: a 1 px checker on the mid band
      if (a < 0.4 && b > 1.5) c = cel.hi; // the pixel on the lit edge
      if (cel.weather && c === cel.hi) { const hw = hashN(x, y, (style.id ?? 1) + 7); if (hw < 0.3) c = cel.light; else if (hw > 0.95) c = SHELL.white; } // new skin: weathered edge
      if (style.speck && (c === cel.light || c === cel.mid)) {
        const h = hashN(x, y, style.id ?? 1);
        if (h < 0.022) c = style.speck[0] === c ? style.speck[1] : style.speck[0]; else if (h > 0.992) c = cel.shade;
      }
      L.px[toIdx(x, y)] = c; L.glow[toIdx(x, y)] = 0; L.part[toIdx(x, y)] = style.id ?? 0;
      continue;
    }
    const up = runOut(mask, x, y, LIGHT[0], LIGHT[1], 4), dn = runOut(mask, x, y, -LIGHT[0], -LIGHT[1], 4);
    let c = base;
    if (up === 1 || (up === 2 && style.band2 && hashN(x, y, 3) < 0.9)) c = hi;
    else if (dn === 1 || (dn === 2 && style.band2 && hashN(x, y, 5) < 0.6)) c = lo;
    if (style.hi2 && up === 1 && runOut(mask, x, y, LIGHT[0], 0, 3) === 1) c = style.hi2; // the lit corner
    if (style.speck && c === base) {
      const h = hashN(x, y, style.id ?? 1);
      if (h < 0.018) c = style.speck[1]; else if (h > 0.985) c = style.speck[0];
    }
    L.px[toIdx(x, y)] = c;
    L.glow[toIdx(x, y)] = 0;
    L.part[toIdx(x, y)] = style.id ?? 0;
  }
}

// weathered ivory stone (Night 02 art pass): the big lit planes are ivory, a bone band turns away from the light, slate is the
// shadow side and charcoal the last pixel; the lit edge is a 1 px warm white. 5 flat tones, no gradient.
const STONE = { cel: { hi: SHELL.white, light: SHELL.ivory, mid: SHELL.bone, shade: SHELL.slate, deep: SHELL.char }, speck: [SHELL.bone, SHELL.slate] };
const IRON = { base: SHELL.slate, hi: SHELL.lav, lo: SHELL.char, speck: [SHELL.lav, SHELL.char], band2: true }; // the fists and hands: dark iron-grey stone
const IVORY = { base: SHELL.ivory, hi: SHELL.white, lo: SHELL.bone, hi2: SHELL.white };
const RUST = { base: SHELL.rust, hi: SHELL.rust_hi, lo: SHELL.char };
const DARK = { base: SHELL.char, hi: SHELL.slate, lo: SHELL.ink };

const lerp = (a, b, t) => a + (b - a) * t;

/** 2-bone IK in the screen plane: shoulder S, target T, lengths a, b, elbow bows toward `bend` (1 = down / back, -1 = up) */
function ik(S, T, a, b, bend, side) {
  let dx = T[0] - S[0], dy = T[1] - S[1], d = Math.hypot(dx, dy);
  const reach = a + b - 0.5;
  if (d > reach) { dx *= reach / d; dy *= reach / d; d = reach; }
  const dd = Math.max(d, Math.abs(a - b) + 0.5);
  const x = (dd * dd + a * a - b * b) / (2 * dd), h = Math.sqrt(Math.max(0, a * a - x * x));
  const ux = dx / (d || 1), uy = dy / (d || 1);
  // the perpendicular on the outer side (away from the body centre) when bend = 1
  const nx = -uy, ny = ux;
  let sgn = bend * (nx * side + ny * 0.6 >= 0 ? 1 : -1);
  const E = [S[0] + ux * x + nx * h * sgn, S[1] + uy * x + ny * h * sgn];
  return { E, W: [S[0] + dx, S[1] + dy] };
}

function crackPaths() {
  // polylines (feet origin, [x, y, x, y ...]) per group; `main` ones are drawn 2 px wide once they glow
  return {
    chest: { main: [[0, -78, 2, -71, -1, -65, 3, -59, 1, -53]], branch: [[2, -71, 9, -69, 13, -63], [-1, -65, -8, -62, -12, -56], [3, -59, 9, -57, 11, -51], [-8, -62, -10, -68]] },
    belly: { main: [[3, -53, 6, -47, 4, -41, 8, -35]], branch: [[4, -41, -2, -38, -5, -33], [6, -47, 12, -44]] },
    shoulderL: { main: [[-21, -85, -17, -78, -20, -71]], branch: [[-17, -78, -11, -80], [-20, -71, -25, -67]] },
    shoulderR: { main: [[22, -84, 18, -77, 21, -70]], branch: [[18, -77, 12, -75], [21, -70, 26, -66]] },
    crown: { main: [[1, -110, 2, -104, 0, -100]], branch: [[2, -104, 7, -101]] },
    flank: { main: [[-21, -61, -25, -53, -22, -45], [23, -59, 26, -51, 22, -43]], branch: [[-25, -53, -29, -50], [26, -51, 30, -46]] },
  };
}
const CRACK_LEVELS = { chest: 0, belly: 1, shoulderL: 2, shoulderR: 2, crown: 2, flank: 3 };

function line(L, pts, col, glow, maskFn) {
  for (let i = 0; i + 3 < pts.length; i += 2) {
    const x0 = pts[i], y0 = pts[i + 1], x1 = pts[i + 2], y1 = pts[i + 3], n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
    for (let k = 0; k <= n; k++) {
      const x = Math.round(x0 + ((x1 - x0) * k) / n), y = Math.round(y0 + ((y1 - y0) * k) / n);
      if (maskFn && !maskFn(x, y)) continue;
      L.px[toIdx(x, y)] = col; if (glow) L.glow[toIdx(x, y)] = col;
    }
  }
}

/** Render a pose to a Layer (CW x CH, feet at (AX, AY)). */
export function renderPose(pose, seed = 1) { return NEW ? renderPoseNew(pose, seed) : renderPoseOld(pose, seed); }

function renderPoseOld(pose, seed = 1) {
  const P = { ...REST, ...pose };
  const L = new Layer();
  const ox = AX + (P.shake ? Math.round((hashN(seed, 1, 9) - 0.5) * 2 * P.shake) : 0);
  const oy = AY + (P.shake ? Math.round((hashN(seed, 2, 9) - 0.5) * 2 * P.shake) : 0);
  const X = (x) => ox + x, Y = (y) => oy + y;
  const sag = P.slump, kn = P.kneel;
  const body = P.crouch + P.kneel * 20 - P.rise + P.slump * 5; // px the body sinks
  const lean = P.lean - P.slump * 2;
  // ---- legs (built straight in cell coordinates)
  for (const s of [-1, 1]) {
    const m = new Mask();
    const hipX = X(s * 15 + lean * 0.15), hipY = Y(-30 + body * 0.9);
    const lift = s < 0 ? P.lift_l : P.lift_r, step = s < 0 ? P.step_l : P.step_r;
    const footX = X(s * (20 + P.crouch * 0.45 + kn * 6) + step), footY = Y(-7 - lift);
    const kneeX = X(s * (21 + P.crouch * 0.9 + kn * 10) + step * 0.5), kneeY = Y(lerp(-17 + body * 0.5, -12, kn) - lift * 0.6);
    if (kn > 0.5) m.capsule(hipX, hipY, X(s * 22), Y(-9), 9, 8);
    else { m.capsule(hipX, hipY, kneeX, kneeY, 9, 8.2); m.capsule(kneeX, kneeY, footX, footY, 8.2, 7.6); }
    paint(L, m, { ...STONE, id: 1 });
    // foot slab and a rust anklet
    paint(L, new Mask().rrect(footX - 12, Y(-9 - lift), 25, 9, 3), { ...STONE, id: 2 });
    paint(L, new Mask().rrect(footX - 7, Y(-16 - lift), 15, 4, 1), { ...RUST, id: 3 });
  }
  // ---- pelvis
  paint(L, new Mask().rrect(X(-22 + lean * 0.1), Y(-37 + body * 0.9), 45, 12, 4), { ...STONE, id: 4 });
  // ---- torso: a block that leans (top moves by `lean`, the bottom by a third of it) and sinks with `body`
  const top = -88 + body, bot = -30 + body * 0.9;
  const tm = new Mask();
  tm.poly([[X(-30 + lean), Y(top + 5)], [X(-24 + lean), Y(top)], [X(24 + lean), Y(top)], [X(31 + lean), Y(top + 5)], [X(32 + lean * 0.35), Y(bot - 6)],
    [X(27 + lean * 0.3), Y(bot)], [X(-27 + lean * 0.3), Y(bot)], [X(-32 + lean * 0.35), Y(bot - 6)]]);
  paint(L, tm, { ...STONE, id: 5 });
  // chest plate: an inset darker slab
  const lx = (y) => lean * lerp(1, 0.3, (y - top) / (bot - top)); // lean at a body y
  const cp = new Mask().rrect(X(-17 + lx(top + 12)), Y(top + 9), 35, 24, 3);
  paint(L, cp, { ...STONE, id: 6 });
  // rust belly straps with ivory rivets
  for (const [dy, h] of [[34, 5], [43, 4]]) {
    const y = top + dy;
    paint(L, new Mask().rrect(X(-28 + lx(y)), Y(y), 57, h, 1), { ...RUST, id: 7 });
    for (const rx of [-23, -8, 8, 23]) { L.px[toIdx(X(rx + lx(y)), Y(y + 1))] = SHELL.ivory; }
  }
  // cracks: the body always carries every crack as a charcoal hairline (deep cracks); the glow layer (drawn by the game above 1.0)
  // shows the gold ones the pose's crack level reveals: 0 none, 1 the chest and belly, 2 most (main cracks 2 px wide), 3 all, hot core
  const cp2 = crackPaths();
  const inTorso = (x, y) => [5, 6, 7].includes(L.part[toIdx(x, y)]);
  for (const [name, g] of Object.entries(cp2)) {
    const need = CRACK_LEVELS[name], ok = name === "crown" ? () => true : inTorso;
    const lit = P.crack >= Math.max(1, need);  // chest + belly at 1, shoulders and crown at 2, the flanks at 3
    for (const [kind, list] of [["branch", g.branch], ["main", g.main]]) for (const pts of list) {
      const pp = [];
      for (let i = 0; i < pts.length; i += 2) pp.push(ox + pts[i] + lx(pts[i + 1]), oy + pts[i + 1] + body * 0.7);
      line(L, pp, SHELL.char, false, ok);
      if (!lit) continue;
      line(L, pp.map((v) => v + 1), SHELL.char, false, ok); // a charcoal edge under the gold so it reads on ivory
      line(L, pp, SHELL.gold, true, ok);
      if (kind === "main" && P.crack >= 2) {
        line(L, pp.map((v, i) => v + (i % 2 === 0 ? 1 : 0)), SHELL.gold, true, ok);
        if (P.crack >= 3) line(L, pp, SHELL.hot, true, ok);
      }
    }
  }
  // the core: a small window in the chest plate that shows the Ichor
  const cx = Math.round(X(1 + lx(top + 20))), cy = Math.round(Y(top + 21));
  for (const [dx, dy] of [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]) {
    L.px[toIdx(cx + dx, cy + dy)] = SHELL.rust;
    if (P.crack >= 1) { const g = P.crack >= 3 ? SHELL.hot : SHELL.gold; L.px[toIdx(cx + dx, cy + dy)] = g; L.glow[toIdx(cx + dx, cy + dy)] = g; }
  }
  if (P.crack >= 2) for (const [dx, dy] of [[-2, 0], [2, 0], [0, -2], [0, 2], [-1, -1], [1, 1], [-1, 1], [1, -1]]) { L.px[toIdx(cx + dx, cy + dy)] = SHELL.gold; L.glow[toIdx(cx + dx, cy + dy)] = SHELL.gold; }
  // ---- head (sunk between the shoulders), with a rust neck strap
  const hx = Math.round(lean * 1.05 + P.head[0] - sag * 1), hy = Math.round(-84 + body + P.head[1] + sag * 5 + P.look * -2);
  paint(L, new Mask().rrect(X(hx - 14), Y(hy + 1), 29, 7, 2), { ...RUST, id: 8 }); // neck strap (behind the head)
  paint(L, new Mask().rrect(X(hx - 14), Y(hy - 24), 29, 26, 7), { ...STONE, id: 9 });
  // a heavy brow: a stone block that overhangs the face (its own outline is the shadow line under it)
  paint(L, new Mask().rrect(X(hx - 15), Y(hy - 20), 31, 7, 2), { ...STONE, id: 10 });
  // the eye sockets: a charcoal band under the brow, the nose between them
  for (let yy = 0; yy < 5; yy++) for (let xx = -13; xx <= 13; xx++) { const q = toIdx(X(hx + xx), Y(hy - 12 + yy)); if (L.part[q] === 9) L.px[q] = SHELL.char; }
  for (let yy = 0; yy < 8; yy++) for (let xx = -1; xx <= 0; xx++) { const q = toIdx(X(hx + xx), Y(hy - 12 + yy)); if (L.part[q] === 9) L.px[q] = yy < 5 ? SHELL.slate : SHELL.bone; }
  // two small slits of Ichor in the sockets (they glow); dark when off
  const eyeY = Y(hy - 11 + (P.look > 0 ? -1 : P.look < 0 ? 1 : 0));
  const eyeCols = [SHELL.lav, SHELL.gold, SHELL.gold, SHELL.hot][P.eye];
  for (const ex of [-10, 5]) {
    if (P.eye === 0) { for (let i = 1; i < 4; i++) L.px[toIdx(X(hx + ex) + i, eyeY)] = SHELL.slate; continue; }
    for (let i = 0; i < 5; i++) { L.px[toIdx(X(hx + ex) + i, eyeY)] = eyeCols; L.glow[toIdx(X(hx + ex) + i, eyeY)] = eyeCols; }
    for (let i = 1; i < 4; i++) { const c2 = P.eye >= 3 ? SHELL.hot : SHELL.gold; L.px[toIdx(X(hx + ex) + i, eyeY + 1)] = c2; L.glow[toIdx(X(hx + ex) + i, eyeY + 1)] = c2; }
  }
  // a mouth: a flat charcoal line with the corners turned down a little (a gentle face), and a chip out of the top left
  for (let i = -5; i <= 4; i++) L.px[toIdx(X(hx + i), Y(hy - 3))] = SHELL.char;
  L.px[toIdx(X(hx - 6), Y(hy - 2))] = SHELL.char; L.px[toIdx(X(hx + 5), Y(hy - 2))] = SHELL.char;
  L.px[toIdx(X(hx - 14), Y(hy - 24))] = 0; L.px[toIdx(X(hx - 13), Y(hy - 24))] = 0;
  // ---- arms
  const arms = [{ s: -1, key: "l" }, { s: 1, key: "r" }];
  for (const arm of arms) {
    const s = arm.s, k = arm.key;
    const shoulder = [lean * 0.85 + s * 35, -73 + body * 0.95 + sag * 4];
    const tgt = P["hand_" + k], fist = P["fist_" + k], fd = P["fd_" + k], bend = P["bend_" + k], tell = P["tell_" + k];
    const target = [tgt[0], tgt[1] + (P.crouch > 0 ? 0 : 0)];
    const { E, W } = ik([X(shoulder[0]), Y(shoulder[1])], [X(target[0]), Y(target[1])], 25, 25, bend, s);
    const S = [X(shoulder[0]), Y(shoulder[1])];
    // pauldron
    paint(L, new Mask().ellipse(S[0], S[1] + 1, 13, 12), { ...STONE, hi2: SHELL.lav, id: 11 });
    paint(L, new Mask().rrect(Math.round(S[0] - 9), Math.round(S[1] + 4), 18, 3, 1), { ...RUST, id: 12 });
    // upper arm and forearm (forearm a little thicker toward the cuff)
    paint(L, new Mask().capsule(S[0], S[1] + 2, E[0], E[1], 8, 7.4), { ...STONE, id: 13 });
    if (fist !== "gone" || true) paint(L, new Mask().capsule(E[0], E[1], W[0], W[1], 7.6, 7.8), { ...STONE, id: 14 });
    // rust cuff with the chain ring at the wrist
    // an arm crack (charcoal always; gold from crack 2 on the upper arm, 3 on the forearm)
    for (const [pts, need, id] of [[[E[0] - 2, E[1] - 11, E[0] + 2, E[1] - 5, E[0] - 1, E[1] + 1], 2, 13], [[(E[0] + W[0]) / 2 - 2, (E[1] + W[1]) / 2 - 4, (E[0] + W[0]) / 2 + 2, (E[1] + W[1]) / 2 + 3], 3, 14]]) {
      const ok = (x, y) => L.part[toIdx(x, y)] === id;
      line(L, pts, SHELL.char, false, ok);
      if (P.crack >= need) { line(L, pts.map((v) => v + 1), SHELL.char, false, ok); line(L, pts, SHELL.gold, true, ok); }
    }
    paint(L, new Mask().ellipse(W[0], W[1], 8.5, 6.5), { ...RUST, id: 15 });
    L.px[toIdx(Math.round(W[0]), Math.round(W[1]))] = SHELL.gold;
    drawHand(L, W, fist, fd, s, tell, k);
  }
  return L;
}

function drawHand(L, W, fist, fd, s, tell, key) {
  if (NEW) return drawHandNew(L, W, fist, fd, s, tell, key);
  const [wx, wy] = W;
  const glowTell = tell ? 1 : 0;
  const ivory = glowTell ? { base: SHELL.gold, hi: SHELL.hot, lo: SHELL.rust, hi2: SHELL.white, id: 17 } : { ...IRON, id: 16 };
  if (fist === "gone") {
    // the empty socket: a short chain hanging from the cuff
    // (the chain itself is drawn live by GolemFist from the cuff ring)
    return;
  }
  // centre of the fist block relative to the wrist by direction
  const off = fd === "f" ? [s * 15, 0] : fd === "u" ? [0, -14] : [0, 14];
  const cx = wx + off[0], cy = wy + off[1];
  if (fist === "closed" || fist === "rock") {
    const w = fd === "f" ? 26 : 28, h = fd === "f" ? 26 : 24;
    const m = new Mask().rrect(Math.round(cx - w / 2), Math.round(cy - h / 2), w, h, 5);
    paint(L, m, ivory);
    // knuckle grooves on the face side, a thumb bump
    const gx = fd === "f" ? Math.round(cx + s * (w / 2 - 6)) : Math.round(cx);
    for (let i = -1; i <= 1; i++) {
      if (fd === "f") for (let j = 0; j < 5; j++) L.px[toIdx(gx, Math.round(cy - 7 + i * 6 + j))] = L.px[toIdx(gx, Math.round(cy - 7 + i * 6 + j))] === 0 ? 0 : SHELL.bone;
      else for (let j = 0; j < 5; j++) L.px[toIdx(Math.round(cx - 9 + (i + 1) * 6 + j - 1), Math.round(cy + (fd === "u" ? -h / 2 + 4 : h / 2 - 5)))] = SHELL.bone;
    }
    // rivets
    for (const [rx, ry] of [[-9, -6], [8, -6]]) L.px[toIdx(Math.round(cx + rx), Math.round(cy + ry))] = glowTell ? SHELL.hot : SHELL.lav;
    if (glowTell) for (let y = Math.round(cy - h / 2); y <= Math.round(cy + h / 2); y++) for (let x = Math.round(cx - w / 2); x <= Math.round(cx + w / 2); x++) if (L.part[toIdx(x, y)] === 17) L.glow[toIdx(x, y)] = L.px[toIdx(x, y)];
  } else if (fist === "cupped") {
    // a bowl: palm facing up, fingers curled up at the front edge (the cradle)
    const m = new Mask().rrect(Math.round(cx - 15), Math.round(wy + 5), 30, 9, 4);
    paint(L, m, { ...IRON, id: 16 });
    const rim = new Mask().rrect(Math.round(cx + (s > 0 ? 3 : -15)), Math.round(wy - 6), 12, 13, 4);
    paint(L, rim, { ...IRON, id: 16 });
    for (let i = 0; i < 3; i++) L.px[toIdx(Math.round(cx + (s > 0 ? 5 : -13) + i * 4), Math.round(wy - 2))] = SHELL.bone;
  } else if (fist === "open" || fist === "claw") {
    // palm and four fingers; claw: fingers spread and bent
    const palm = new Mask().rrect(Math.round(cx - 11), Math.round(cy - 8), 22, 16, 4);
    paint(L, palm, { ...IRON, id: 16 });
    for (let i = 0; i < 4; i++) {
      const fx = cx - 10 + i * 6.6, spread = fist === "claw" ? (i - 1.5) * 3 : (i - 1.5) * 0.8;
      const tipY = cy - (fd === "u" ? 0 : 0) + (fd === "d" ? 20 : -20 * 0);
      const dirY = fd === "u" ? -1 : 1;
      const fm = new Mask().capsule(fx, cy + dirY * 6, fx + spread, cy + dirY * (fist === "claw" ? 19 : 16), 2.6, 2.1);
      paint(L, fm, { ...IRON, id: 16 });
      if (fist === "claw") L.px[toIdx(Math.round(fx + spread), Math.round(cy + dirY * 19))] = SHELL.char;
    }
  }
}

/** Compose a Layer into RGBA bytes (alpha 0 / 255) and a glow RGBA (only the emissive pixels). */
export function layerToRGBA(L, white = false) {
  const rgba = new Uint8ClampedArray(CW * CH * 4), glow = new Uint8ClampedArray(CW * CH * 4);
  for (let i = 0; i < CW * CH; i++) {
    const c = L.px[i], g = L.glow[i];
    if (c) { const o = i * 4; const cc = white ? SHELL.white : c; rgba[o] = cc & 255; rgba[o + 1] = (cc >>> 8) & 255; rgba[o + 2] = (cc >>> 16) & 255; rgba[o + 3] = 255; }
    if (g) { const o = i * 4; glow[o] = g & 255; glow[o + 1] = (g >>> 8) & 255; glow[o + 2] = (g >>> 16) & 255; glow[o + 3] = 255; }
  }
  return { rgba, glow };
}

/** Shoulder, hand target and bone lengths of an arm (feet origin). The new skin has longer arms, higher shoulders and hands that hang lower. */
function armGeo(P, k, s, body, lean) {
  const t = P["hand_" + k];
  if (!NEW) return { sh: [lean * 0.85 + s * 35, -73 + body * 0.95 + P.slump * 4], t: [t[0], t[1]], a: 25, b: 25 };
  const droop = 10 * Math.max(0, Math.min(1, 1 - Math.abs(t[1] + 50) / 40)); // hands near the thighs hang 10 px lower: long arms
  return { sh: [lean * 0.85 + s * 37, -77 + body * 0.95 + P.slump * 4], t: [t[0], t[1] + droop], a: 28, b: 28 };
}

/** Where things are in a rendered pose, in cell coordinates (for sockets). */
export function socketsOf(pose) {
  const P = { ...REST, ...pose };
  const body = P.crouch + P.kneel * 20 - P.rise + P.slump * 5, lean = P.lean - P.slump * 2;
  const top = NEW ? -88 + body : -88 + body;
  const lx = (y) => lean * lerp(1, 0.3, (y - top) / (-30 + body * 0.9 - top));
  const out = { feet: [AX, AY], chest: [AX + 1 + lx(top + (NEW ? 25 : 20)), AY + top + (NEW ? 26 : 21)], head: [AX + lean * 1.05 + P.head[0], AY - (NEW ? 94 : 96) + body + P.head[1]] };
  for (const [k, s] of [["l", -1], ["r", 1]]) {
    const g = armGeo(P, k, s, body, lean);
    const { W } = ik([g.sh[0], g.sh[1]], [g.t[0], g.t[1]], g.a, g.b, P["bend_" + k], s);
    out["wrist_" + k] = [AX + Math.round(W[0]), AY + Math.round(W[1])];
    const fd = P["fd_" + k];
    const off = fd === "f" ? [s * 15, 0] : fd === "u" ? [0, -14] : [0, 14];
    out["hand_" + k] = [AX + Math.round(W[0] + off[0]), AY + Math.round(W[1] + off[1])];
  }
  return out;
}

/** A lone fist (the launched one), facing +x, drawn in a scratch Layer: `tell` = the gold parryable one. */
export function renderFist(tell) {
  const L = new Layer();
  (NEW ? drawHandNew : drawHand)(L, [AX - 14, AY - 60], "closed", "f", 1, tell ? 1 : 0, "r");
  return L;
}

// ====================================================================================================================
// THE NEW SKIN (Run 03, block B3): a scrapped academy safety golem. Dark slate and charcoal stone, a broken 1 px weathered-ivory
// edge on the lit side only, rusted restraint bands and chains (leather + umbra), a cracked academy crest on the chest, Ichor gold
// in the cracks and one narrow gold eye slit. Hunched: raised pauldron slabs, a head sunk between them, long arms, catcher hands.
// Master-palette colours only; no pink (wine / skin) and no tan plane fills.
// ====================================================================================================================
const STONE_N = { cel: { hi: SHELL.ivory, light: SHELL.slate, mid: SHELL.slate, shade: SHELL.char, deep: SHELL.night, dither: true, weather: true }, speck: [SHELL.char, SHELL.slate] };
const IRON_N = { cel: { hi: SHELL.ivory, light: SHELL.char, mid: SHELL.char, shade: SHELL.night, deep: SHELL.night, dither: true, dc: SHELL.slate, weather: true }, speck: [SHELL.slate, SHELL.night] };
const RUST_N = { base: SHELL.lea_m, hi: SHELL.umbra, lo: SHELL.lea_d, speck: [SHELL.umbra, SHELL.lea_d] };

/** A chain from (x0, y0) to (x1, y1): links every 3 px, alternating flat (3x2) and edge-on (2x3), rust brown with an umbra glint and an ink hole. */
function chain(L, x0, y0, x1, y1) {
  const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1), steps = Math.max(1, Math.ceil(n / 3));
  for (let k = 0; k <= steps; k++) {
    const x = Math.round(x0 + ((x1 - x0) * k) / steps), y = Math.round(y0 + ((y1 - y0) * k) / steps);
    const rows = k % 2 === 0
      ? [[SHELL.umbra, SHELL.lea_m, SHELL.lea_m], [SHELL.lea_d, SHELL.ink, SHELL.lea_d]]
      : [[SHELL.lea_m, SHELL.lea_m], [SHELL.lea_d, SHELL.ink], [SHELL.lea_d, SHELL.lea_d]];
    rows.forEach((row, j) => row.forEach((c, i) => { const q = toIdx(x + i - 1, y + j - 1); L.px[q] = c; L.glow[q] = 0; L.part[q] = 18; }));
  }
}

function renderPoseNew(pose, seed = 1) {
  const P = { ...REST, ...pose };
  const L = new Layer();
  const ox = AX + (P.shake ? Math.round((hashN(seed, 1, 9) - 0.5) * 2 * P.shake) : 0);
  const oy = AY + (P.shake ? Math.round((hashN(seed, 2, 9) - 0.5) * 2 * P.shake) : 0);
  const X = (x) => ox + x, Y = (y) => oy + y;
  const sag = P.slump, kn = P.kneel;
  const body = P.crouch + P.kneel * 20 - P.rise + P.slump * 5;
  const lean = P.lean - P.slump * 2;
  // ---- legs: thick stone columns, a foot slab, a rust anklet with a chain across it
  for (const s of [-1, 1]) {
    const m = new Mask();
    const hipX = X(s * 15 + lean * 0.15), hipY = Y(-30 + body * 0.9);
    const lift = s < 0 ? P.lift_l : P.lift_r, step = s < 0 ? P.step_l : P.step_r;
    const footX = X(s * (20 + P.crouch * 0.45 + kn * 6) + step), footY = Y(-7 - lift);
    const kneeX = X(s * (21 + P.crouch * 0.9 + kn * 10) + step * 0.5), kneeY = Y(lerp(-17 + body * 0.5, -12, kn) - lift * 0.6);
    if (kn > 0.5) m.capsule(hipX, hipY, X(s * 22), Y(-9), 9.5, 8.5);
    else { m.capsule(hipX, hipY, kneeX, kneeY, 9.5, 8.6); m.capsule(kneeX, kneeY, footX, footY, 8.6, 8); }
    paint(L, m, { ...STONE_N, id: 1 });
    paint(L, new Mask().rrect(footX - 13, Y(-9 - lift), 27, 9, 3), { ...STONE_N, id: 2 });
    paint(L, new Mask().rrect(footX - 8, Y(-17 - lift), 17, 5, 1), { ...RUST_N, id: 3 });
    chain(L, footX - 6, Y(-15 - lift), footX + 6, Y(-15 - lift));
  }
  // ---- pelvis
  paint(L, new Mask().rrect(X(-23 + lean * 0.1), Y(-37 + body * 0.9), 47, 12, 4), { ...STONE_N, id: 4 });
  // ---- torso: a rounded, forward-slumped block with wide raised shoulders (top moves by `lean`, the bottom by a third of it)
  const top = -88 + body, bot = -30 + body * 0.9;
  const lx = (y) => lean * lerp(1, 0.3, (y - top) / (bot - top));
  const tm = new Mask();
  tm.poly([[X(-35 + lean), Y(top + 6)], [X(-28 + lean), Y(top - 1)], [X(28 + lean), Y(top - 1)], [X(35 + lean), Y(top + 6)], [X(32 + lean * 0.35), Y(bot - 10)],
    [X(27 + lean * 0.3), Y(bot)], [X(-27 + lean * 0.3), Y(bot)], [X(-32 + lean * 0.35), Y(bot - 10)]]);
  paint(L, tm, { ...STONE_N, id: 5 });
  // rusted restraint bands round the belly, umbra rivets
  for (const [dy, h] of [[36, 5], [45, 4]]) {
    const y = top + dy;
    paint(L, new Mask().rrect(X(-28 + lx(y)), Y(y), 57, h, 1), { ...RUST_N, id: 7 });
    for (const rx of [-23, -8, 8, 23]) L.px[toIdx(X(rx + lx(y)), Y(y + 1))] = SHELL.umbra;
  }
  // chains hang from the shoulders down the sides of the chest to the upper band
  for (const sx of [-23, 23]) chain(L, X(sx + lx(top + 4)), Y(top + 5), X(sx + lx(top + 34)), Y(top + 34));
  // the trapezius: stone slopes from the pauldrons up to the head, so the head sits sunk between them
  paint(L, new Mask().poly([[X(-34 + lean), Y(top + 5)], [X(-17 + lean * 1.02), Y(top - 12)], [X(17 + lean * 1.02), Y(top - 12)], [X(34 + lean), Y(top + 5)]]), { ...STONE_N, id: 19 });
  // the academy crest: a shield with a pointed foot, an ivory frame, a dark field, a four-point star; cracked down the middle (cracks drawn below)
  const cx0 = Math.round(X(1 + lx(top + 20)));
  const crest = new Mask().poly([[cx0 - 15, Y(top + 8)], [cx0 + 15, Y(top + 8)], [cx0 + 15, Y(top + 26)], [cx0 + 8, Y(top + 36)], [cx0, Y(top + 40)], [cx0 - 8, Y(top + 36)], [cx0 - 15, Y(top + 26)]]);
  paint(L, crest, { ...STONE_N, id: 6 });
  for (let y = crest.y0; y <= crest.y1; y++) for (let x = crest.x0; x <= crest.x1; x++) {
    if (!crest.has(x, y)) continue;
    const edge = !crest.has(x - 1, y) || !crest.has(x + 1, y) || !crest.has(x, y - 1) || !crest.has(x, y + 1);
    const q = toIdx(x, y);
    if (edge) L.px[q] = hashN(x, y, 41) < 0.25 ? SHELL.slate : SHELL.ivory; // a weathered ivory frame
    else L.px[q] = hashN(x, y, 43) < 0.05 ? SHELL.night : SHELL.char;
  }
  const sy = Math.round(Y(top + 17));
  for (let i = -3; i <= 3; i++) { L.px[toIdx(cx0 + i, sy)] = SHELL.ivory; L.px[toIdx(cx0, sy + i)] = SHELL.ivory; }
  for (const [dx, dy] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) L.px[toIdx(cx0 + dx, sy + dy)] = SHELL.ivory;
  L.px[toIdx(cx0, sy)] = SHELL.white;
  // cracks: always an ink hairline; the gold ones come from the pose's crack level (glow layer): 0 none, 1 chest + belly, 2 most, 3 all + hot core
  const cp2 = crackPaths();
  const inTorso = (x, y) => [5, 6, 7, 19].includes(L.part[toIdx(x, y)]);
  for (const [name, g] of Object.entries(cp2)) {
    const need = CRACK_LEVELS[name], ok = name === "crown" ? (x, y) => [9, 10, 19].includes(L.part[toIdx(x, y)]) : inTorso;
    const lit = P.crack >= Math.max(1, need);
    for (const [kind, list] of [["branch", g.branch], ["main", g.main]]) for (const pts of list) {
      const pp = [];
      for (let i = 0; i < pts.length; i += 2) pp.push(ox + pts[i] + lx(pts[i + 1]), oy + pts[i + 1] + body * 0.7);
      line(L, pp, SHELL.ink, false, ok);
      if (!lit) continue;
      line(L, pp.map((v) => v + 1), SHELL.ink, false, ok); // a dark edge under the gold so it reads on slate
      line(L, pp, SHELL.gold, true, ok);
      if (kind === "main" && P.crack >= 2) {
        line(L, pp.map((v, i) => v + (i % 2 === 0 ? 1 : 0)), SHELL.gold, true, ok);
        if (P.crack >= 3) line(L, pp, SHELL.hot, true, ok);
      }
    }
  }
  // the core: a small window at the foot of the crest that shows the Ichor
  const cx = cx0, cy = Math.round(Y(top + 27));
  for (const [dx, dy] of [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]) {
    L.px[toIdx(cx + dx, cy + dy)] = SHELL.lea_d;
    if (P.crack >= 1) { const g = P.crack >= 3 ? SHELL.hot : SHELL.gold; L.px[toIdx(cx + dx, cy + dy)] = g; L.glow[toIdx(cx + dx, cy + dy)] = g; }
  }
  if (P.crack >= 2) for (const [dx, dy] of [[-2, 0], [2, 0], [0, -2], [0, 2], [-1, -1], [1, 1], [-1, 1], [1, -1]]) { L.px[toIdx(cx + dx, cy + dy)] = SHELL.gold; L.glow[toIdx(cx + dx, cy + dy)] = SHELL.gold; }
  // ---- head: sunk low between the shoulders, a heavy brow, one gold eye slit, a vent grille, a rusted collar chain
  const hx = Math.round(lean * 1.05 + P.head[0] - sag * 1), hy = Math.round(-81 + body + P.head[1] + sag * 5 + P.look * -2);
  paint(L, new Mask().rrect(X(hx - 14), Y(hy + 1), 29, 7, 2), { ...RUST_N, id: 8 });
  chain(L, X(hx - 10), Y(hy + 4), X(hx + 10), Y(hy + 4));
  paint(L, new Mask().rrect(X(hx - 14), Y(hy - 23), 29, 25, 6), { ...STONE_N, id: 9 });
  paint(L, new Mask().rrect(X(hx - 15), Y(hy - 19), 31, 8, 2), { ...STONE_N, id: 10 });
  for (let yy = 0; yy < 5; yy++) for (let xx = -13; xx <= 13; xx++) { const q = toIdx(X(hx + xx), Y(hy - 10 + yy)); if (L.part[q] === 9) L.px[q] = SHELL.night; } // the dark socket band under the brow
  const eyeY = Y(hy - 9 + (P.look > 0 ? -1 : P.look < 0 ? 1 : 0));
  const lvl = P.eye;
  if (lvl === 0) { for (let i = -3; i <= 3; i++) L.px[toIdx(X(hx) + i, eyeY)] = SHELL.slate; }
  else {
    const c0 = lvl === 1 ? SHELL.ichor2 : SHELL.gold, c1 = lvl >= 3 ? SHELL.hot : c0;
    const half = lvl === 1 ? 3 : 5; // the slit: 7 px dim, 11 px bright, the lower row 2 px shorter (a tapered slit)
    for (let i = -half; i <= half; i++) { const q = toIdx(X(hx) + i, eyeY); L.px[q] = (lvl >= 3 && Math.abs(i) <= 2) ? SHELL.hot : c0; L.glow[q] = L.px[q]; }
    for (let i = -half + 1; i <= half - 1; i++) { const q = toIdx(X(hx) + i, eyeY + 1); L.px[q] = c1; L.glow[q] = c1; }
  }
  for (const gx of [-4, 0, 4]) for (let j = 0; j < 3; j++) { const q = toIdx(X(hx + gx), Y(hy - 4 + j)); if (L.part[q] === 9) L.px[q] = SHELL.night; } // the vent grille
  L.px[toIdx(X(hx - 14), Y(hy - 23))] = 0; L.px[toIdx(X(hx - 13), Y(hy - 23))] = 0;
  // ---- arms
  for (const arm of [{ s: -1, key: "l" }, { s: 1, key: "r" }]) {
    const s = arm.s, k = arm.key;
    const g = armGeo(P, k, s, body, lean);
    const fist = P["fist_" + k], fd = P["fd_" + k], bend = P["bend_" + k], tell = P["tell_" + k];
    const { E, W } = ik([X(g.sh[0]), Y(g.sh[1])], [X(g.t[0]), Y(g.t[1])], g.a, g.b, bend, s);
    const S = [X(g.sh[0]), Y(g.sh[1])];
    // pauldron: a raised slab with a rust strap and two rivets
    paint(L, new Mask().rrect(Math.round(S[0] - 15), Math.round(S[1] - 12), 30, 19, 6), { ...STONE_N, id: 11 });
    paint(L, new Mask().rrect(Math.round(S[0] - 10), Math.round(S[1] + 3), 20, 3, 1), { ...RUST_N, id: 12 });
    L.px[toIdx(S[0] - 7, S[1] + 4)] = SHELL.umbra; L.px[toIdx(S[0] + 7, S[1] + 4)] = SHELL.umbra;
    paint(L, new Mask().capsule(S[0], S[1] + 3, E[0], E[1], 8.6, 7.8), { ...STONE_N, id: 13 });
    paint(L, new Mask().capsule(E[0], E[1], W[0], W[1], 8, 9), { ...IRON_N, id: 14 });
    for (const [pts, need, id] of [[[E[0] - 2, E[1] - 12, E[0] + 2, E[1] - 5, E[0] - 1, E[1] + 1], 2, 13], [[(E[0] + W[0]) / 2 - 2, (E[1] + W[1]) / 2 - 4, (E[0] + W[0]) / 2 + 2, (E[1] + W[1]) / 2 + 3], 3, 14]]) {
      const ok = (x, y) => L.part[toIdx(x, y)] === id;
      line(L, pts, SHELL.ink, false, ok);
      if (P.crack >= need) { line(L, pts.map((v) => v + 1), SHELL.ink, false, ok); line(L, pts, SHELL.gold, true, ok); }
    }
    // restraint cuff at the wrist with a chain ring
    paint(L, new Mask().ellipse(W[0], W[1], 10, 7), { ...RUST_N, id: 15 });
    chain(L, W[0] - 7, W[1] + 1, W[0] + 7, W[1] + 1);
    L.px[toIdx(Math.round(W[0]), Math.round(W[1]) - 3)] = SHELL.gold;
    drawHandNew(L, W, fist, fd, s, tell, k);
  }
  return L;
}

function drawHandNew(L, W, fist, fd, s, tell, key) {
  const [wx, wy] = W;
  const glowTell = tell ? 1 : 0;
  const style = glowTell ? { base: SHELL.gold, hi: SHELL.hot, lo: SHELL.lea_m, hi2: SHELL.white, id: 17 } : { ...IRON_N, id: 16 };
  if (fist === "gone") return;
  const off = fd === "f" ? [s * 16, 0] : fd === "u" ? [0, -15] : [0, 15];
  const cx = wx + off[0], cy = wy + off[1];
  if (fist === "closed" || fist === "rock") {
    const w = fd === "f" ? 29 : 31, h = fd === "f" ? 28 : 26;
    paint(L, new Mask().rrect(Math.round(cx - w / 2), Math.round(cy - h / 2), w, h, 5), style);
    const gx = fd === "f" ? Math.round(cx + s * (w / 2 - 6)) : Math.round(cx);
    for (let i = -1; i <= 1; i++) {
      if (fd === "f") for (let j = 0; j < 5; j++) { const q = toIdx(gx, Math.round(cy - 7 + i * 6 + j)); if (L.px[q]) L.px[q] = glowTell ? SHELL.lea_m : SHELL.night; }
      else for (let j = 0; j < 5; j++) { const q = toIdx(Math.round(cx - 9 + (i + 1) * 6 + j - 1), Math.round(cy + (fd === "u" ? -h / 2 + 4 : h / 2 - 5))); if (L.px[q]) L.px[q] = glowTell ? SHELL.lea_m : SHELL.night; }
    }
    for (const [rx, ry] of [[-9, -6], [8, -6]]) L.px[toIdx(Math.round(cx + rx), Math.round(cy + ry))] = glowTell ? SHELL.hot : SHELL.umbra;
    if (glowTell) for (let y = Math.round(cy - h / 2); y <= Math.round(cy + h / 2); y++) for (let x = Math.round(cx - w / 2); x <= Math.round(cx + w / 2); x++) if (L.part[toIdx(x, y)] === 17) L.glow[toIdx(x, y)] = L.px[toIdx(x, y)];
  } else if (fist === "cupped") {
    // the catcher's bowl: palm up, fingers curled up at the front edge
    paint(L, new Mask().rrect(Math.round(cx - 18), Math.round(wy + 5), 36, 10, 4), { ...STONE_N, id: 16 });
    paint(L, new Mask().rrect(Math.round(cx + (s > 0 ? 4 : -16)), Math.round(wy - 7), 13, 15, 4), { ...STONE_N, id: 16 });
    for (let i = 0; i < 30; i++) { const q = toIdx(Math.round(cx - 15 + i), Math.round(wy + 5)); if (L.px[q] && hashN(i, 3, 61) < 0.75) L.px[q] = SHELL.ivory; } // the lit lip of the bowl
    for (let i = 0; i < 3; i++) for (const dy of [-3, -2]) L.px[toIdx(Math.round(cx + (s > 0 ? 6 : -14) + i * 4), Math.round(wy + dy))] = SHELL.night;
  } else if (fist === "open" || fist === "claw") {
    // a broad catcher mitt: a wide palm and four thick fingers; claw: spread and bent
    paint(L, new Mask().rrect(Math.round(cx - 13), Math.round(cy - 9), 26, 18, 4), { ...IRON_N, id: 16 });
    for (let i = 0; i < 4; i++) {
      const fx = cx - 11 + i * 7.3, spread = fist === "claw" ? (i - 1.5) * 3 : (i - 1.5) * 0.8;
      const dirY = fd === "u" ? -1 : 1;
      paint(L, new Mask().capsule(fx, cy + dirY * 6, fx + spread, cy + dirY * (fist === "claw" ? 21 : 18), 3.1, 2.5), { ...IRON_N, id: 16 });
      if (fist === "claw") L.px[toIdx(Math.round(fx + spread), Math.round(cy + dirY * 21))] = SHELL.ivory;
    }
  }
}

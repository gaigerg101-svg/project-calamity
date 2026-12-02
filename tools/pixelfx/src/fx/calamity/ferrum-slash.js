// The crescent, echo, trail, glint and spark recipe is adapted from Sprite Fusion's open-source slash
// (https://www.spritefusion.com/pixel-art-vfx/slash), MIT License, Copyright (c) 2026 Hugo Duprez.
import { Particles, P, Rng, fit, sparkle, clamp, smooth, ease, TAU, READY } from "../../core/index.js";
// CALAMITY ADDITION: adapted from pixelfx melee/sword-slash (same MIT recipe). Changes: the origin is the centre of the swing (the hero's
// chest) so angle variants rotate about the chest; a `reach` option scales the swing to the 48 px hero; sparks are slower and shorter so the
// whole effect fits the 96 px slash-arc budget; the stand-in actor and its act stay as the reference for the timing.
// CALAMITY DAY 01: arc options so one recipe per move fits the hero's own blade path (docs/day01/research_pixelfx.md 4):
// a0 / a1 = start and end angle in degrees (0 = ahead, + = clockwise on screen), sy = vertical squash, rot = tilt in degrees,
// width = crescent thickness in px; and timing options: delay (s before the head starts), sweep (s for the head to cross the arc),
// lag (s the tail trails the head; -1 = the old whip: the whole crescent at once, then the tail chases it). With lag >= 0 the smear
// FOLLOWS the blade tip instead of popping in whole, so each sheet frame sits on the part of the arc the blade is crossing.
// ground = px below the origin where sparks and shavings land (an arc that dips under the feet needs it a little lower).
// clip = px below the origin where the smear and its trace stop (the floor under the hero: an arc that dips under the feet
// is cut at the floor instead of painting over it).
// glow = radius of the light that rides the head (dithered pixels: a big one grows the sheet past the 96 px arc budget).

export const meta = {
  name: "Ferrum slash arc",
  desc: "The Ferrum sword's slash: a thick crimson crescent whips over the shoulder in two frames, trails off in a dotted path, glints at the tip and throws a few sparks.",
  tags: ["melee", "slash", "sword", "ferrum", "directional", "one-shot", "calamity"],
  size: [136, 104],
  origin: [50, 66],
  duration: 0.75,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: {
    // Ferrum ramp (art/palette.json ramps.ferrum) + white heart; sparks stay ferrum/white so the crimson reads as one school
    palette: ["#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"],
    sparks: ["#f8f2e0", "#ff7a66", "#e0314a", "#9a1d3c"],
    radius: 32,
    spark: 0.5,
    seed: 2,
    a0: -146.1,
    a1: 54.4,
    sy: 0.6,
    rot: -21.8,
    width: 12,
    delay: 0,
    sweep: 0.06,
    lag: -1,
    glow: 40,
    ground: 26,
    clip: 999,
  },
};

const GUARD = { ...READY, weapon: "sword", fx: 12, fy: -21, sa: -0.85 };
// the blade goes back past his head, then lags behind the hand on the way through, so the wrist breaks and it whips
const WIND = { ...GUARD, x: -8, crouch: 4, lean: -4, fx: -7, fy: -35, sa: -2.65, bx: 9, by: -25, armsFront: true, ffx: 9, fbx: -8 };
const CUT = { ...GUARD, x: 0, crouch: 2, lean: 3, fx: 16, fy: -37, sa: -1.45, bx: -7, by: -24, ffx: 11, fbx: -10, ghost: 1 };
const DOWN = { ...GUARD, x: 2, crouch: 5, lean: 5, fx: 20, fy: -21, sa: 0.62, bx: -9, by: -24, ffx: 13, fbx: -10, toeB: true };
export const act = {
  target: { x: 58 },
  poses: [
    [-0.55, { ...GUARD, x: -8 }],
    [-0.3, WIND],
    [-0.08, { ...WIND, crouch: 5, lean: -5 }],
    [0, CUT, "snap"],
    [0.06, DOWN, "snap"],
    [0.3, { ...DOWN, x: 3, crouch: 6 }],
    [0.58, { ...GUARD, x: 1, crouch: 3, fx: 15, fy: -21, sa: 0.1, bx: -5, by: -21, ffx: 9, fbx: -7 }],
    [0.86, { ...GUARD, x: -8 }],
  ],
  hits: [{ t: 0.06, stop: 0.14, shake: 0.18, amp: 2, push: 2.8, straw: 18 }],
  dust: [{ t: 0.06, x: 16, n: 7, dir: 1 }, { t: 0.06, x: -11, n: 4, dir: -1 }],
};

// a point on the slash's tilted ellipse
function onArc(s, r, a) {
  const lx = Math.cos(a) * r, ly = Math.sin(a) * r * s.sy, c = Math.cos(s.rot), n = Math.sin(s.rot);
  return [s.cx + lx * c - ly * n, s.cy + lx * n + ly * c];
}

// the smear: thickest just behind the leading edge, tapering to a hair at the tail, white on the outer rim,
// cooling down the ramp with age and towards the tail; the tail dissolves through the dither
function crescent(p, s, ta, L, W, age) {
  if (Math.abs(L) < 0.02 || W < 0.3) return;
  const R = s.ramp, n = R.length, dir = Math.sign(L), span = Math.abs(L), c = Math.cos(s.rot), sn = Math.sin(s.rot), B = s.R + 2;
  p.shade(s.cx - B, s.cy - B, s.cx + B, Math.min(s.cy + B, s.cy + s.clip), (x, y, out) => {
    if (y > s.cy + s.clip) return;
    const dx = x - s.cx, dy = y - s.cy, lx = dx * c + dy * sn, ly = (-dx * sn + dy * c) / s.sy, r = Math.hypot(lx, ly);
    if (r > s.R + 0.5 || r < s.R - W - 1) return;
    let u = (dir * (Math.atan2(ly, lx) - ta)) % TAU;
    if (u < 0) u += TAU;
    if (u > span) return;
    const v = u / span, w = W * Math.pow(Math.sin(Math.PI * Math.pow(v, 2.2)), 0.6);
    if (w < 0.35) return;
    const q = (s.R - r) / w;
    if (q < 0 || q > 1) return;
    // brightest step at the rim while it's young, then darker steps inward, with age and towards the tail
    const ci = q < 0.22 && age < 0.5 ? 0 : Math.round(q * (n - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4);
    out.c = R[n - 1 - clamp(ci, 0, n - 1)];
    out.a = Math.min(1, v / 0.4);
  });
  for (let u = 0; u <= span; u += 0.3) {
    const [x, y] = onArc(s, s.R - W * 0.4, ta + dir * u);
    p.glow(x, y, 5 + W, R[n - 3], 0.22 * (1 - age) * (u / span));
  }
}

// how far along the arc the head and the tail are at time u after the slash's own start
function headOf(s, u) {
  return s.lag >= 0 ? clamp(u / s.sweep) : ease.outExpo(clamp(u / s.sweep));
}
function tailOf(s, u) {
  return s.lag >= 0 ? clamp((u - s.lag) / s.sweep) : smooth(s.sweep + s.hold, s.sweep + s.hold + s.trail, u);
}

function drawSlash(p, s, t) {
  const u = t - s.t0;
  if (u < 0) return;
  const span = s.a1 - s.a0, head = headOf(s, u), tail = tailOf(s, u);
  const age = clamp(u / (s.sweep + s.hold + s.trail));
  if (tail < 1) crescent(p, s, s.a0 + span * tail, span * (head - tail), s.W * (1 - tail * 0.55), age);
  // a dotted trace of the blade's path lingers where the smear has already gone
  const th = 0.7 * (1 - clamp((u - s.sweep - s.hold) / (s.trail + 0.2)));
  if (tail > 0.02 && th > 0)
    for (let k = 0; k <= tail; k += 0.6 / (Math.abs(span) * s.R)) {
      const [x, y] = onArc(s, s.R - 0.5, s.a0 + span * k);
      if (y <= s.cy + s.clip) p.dot(x, y, s.ramp[1], th * (0.4 + 0.6 * k));
    }
}

function tipOf(s) {
  const [x, y] = onArc(s, s.R - s.W * 0.3, s.a1), [x2, y2] = onArc(s, s.R - s.W * 0.3, s.a1 + Math.sign(s.a1 - s.a0) * 0.05);
  const l = Math.hypot(x2 - x, y2 - y) || 1;
  return { x, y, dx: (x2 - x) / l, dy: (y2 - y) / l };
}

export function create(o) {
  const C = fit(o.palette, 7), Rg = new Rng(o.seed), ps = new Particles({ rng: Rg, ground: () => o.ground, sparks: o.sparks });
  const D = Math.PI / 180, R0 = o.radius, a0 = o.a0 * D, a1 = o.a1 * D, lag = o.lag;
  // the main smear, and a thinner echo just inside it a beat behind
  const A = { cx: 0, cy: 0, R: R0, sy: o.sy, rot: o.rot * D, a0, a1, W: o.width, t0: o.delay, sweep: o.sweep, hold: 0.06, trail: 0.24, lag, clip: o.clip, ramp: C };
  const E = { ...A, R: R0 * (33 / 42), W: R0 * (4.5 / 42), a0: a0 + (a1 - a0) * 0.1, a1: a1 - (a1 - a0) * (0.15 / 3.5), t0: o.delay + 0.017, hold: 0.03, trail: 0.2, ramp: C.slice(0, 6) };
  const tip = tipOf(A);
  let t = 0, landed = false;
  return {
    update(dt) {
      t += dt;
      if (!landed && t >= A.t0 + A.sweep) {
        landed = true;
        // sparks off the edge where it stops, and bright shavings flung off the arc
        for (let i = 0; i < 10; i++) {
          const a = Math.atan2(tip.dy, tip.dx) + Rg.range(-0.5, 0.5), sp = Rg.range(150, 400) * o.spark;
          ps.spawn(P.SPARK, tip.x, tip.y, Math.cos(a) * sp, Math.sin(a) * sp, Rg.range(0.12, 0.35));
        }
        for (let i = 0; i < 16; i++) {
          const a = a0 + (a1 - a0) * Rg.range(0.3, 1), [x, y] = onArc(A, A.R, a);
          const ox = x - A.cx, oy = y - A.cy, l = Math.hypot(ox, oy) || 1, sp = Rg.range(30, 100) * o.spark;
          ps.spawn(P.MOTE, x, y, (ox / l) * sp, (oy / l) * sp - 10, Rg.range(0.25, 0.55), C[4 + Rg.int(0, 1)], 0.6);
        }
      }
      ps.update(dt);
    },
    draw(p) {
      drawSlash(p, E, t);
      drawSlash(p, A, t);
      // the tip glints as the edge arrives
      const g = t - A.t0 - A.sweep * (A.lag >= 0 ? 0.95 : 0.6);
      if (g > 0 && g < 0.22) sparkle(p, tip.x, tip.y, 9 * ease.outBack(Math.min(1, g / 0.05)) * (1 - g / 0.22), C[5], C[3], 0.6);
      // light rides the head of the swing
      const tl = t - A.t0;
      if (tl >= 0 && tl < 0.3) {
        const [x, y] = onArc(A, A.R - 4, A.a0 + (A.a1 - A.a0) * headOf(A, tl));
        p.glow(x, y, o.glow, C[3], 0.5 * (1 - tl / 0.3));
      }
      ps.draw(p);
    },
  };
}

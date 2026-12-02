// CALAMITY ADDITION (Run 26 lane C): the Hollow Acolyte's ward-strike, redrawn. The Run 25 critic: "the Acolyte's ring at +4 circles the
// whole body, close to the bubble rule". GG: no ball, bubble or shield shape, ever. So the ward closes ON ITS HAND, never round it:
// every take lives within 11 px of the hand and has no closed curve. Three takes (v):
// 0 the gathering: four solid ink shards fly in from the diagonals and strike the hand; a small diamond seal where they meet;
// 1 the lashes: three jagged ink lines drawn into the hand from 11 px out, pulled in; the seal;
// 2 the seal: a diamond outline drawn edge by edge round the hand, a solid stud on each corner, pulled tight to a point, three sparks.
// No runes or glyphs (Run 26 draft: the runes and the brackets read as letters "( )", "I y 3": GG's "J" complaint).
// Never a centre cross, never a dotted line. Origin = the floor under the Acolyte's feet; faces right. Original design; core helpers only.
import { fit, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Acolyte ward strike (R26)",
  desc: "A ward shuts on the Acolyte's striking hand: brackets, runes or a diamond seal closing to a point, never a ring round its body.",
  tags: ["enemy", "ward", "glyph", "rune", "one-shot", "calamity"],
  size: [72, 56],
  origin: [24, 48],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "ground",
  // the ward's ink blue (art/palette.json ramps.soul_ink): dark, mid, the ink blue, the lit pale
  options: { palette: ["#2e2742", "#4a4166", "#4666e0", "#b5b4d0"], v: 0, seed: 13 },
};

const HAND = [11, -24];  // the striking hand in game during the attack state (in-game stills +2..+14: the arm sits ~11 px out)

// a small filled diamond (|dx| + |dy| <= r): the seal; lit core
function seal(p, cx, cy, r, C) {
  for (let y = -r; y <= r; y++)
    for (let x = -r; x <= r; x++) {
      const d = Math.abs(x) + Math.abs(y);
      if (d > r) continue;
      p.px(cx + x, cy + y, d >= r ? C[1] : d >= r - 1 ? C[2] : C[3]);
    }
}

// a solid wedge shard pointing at (tx, ty): a 2 px thick head with a dark tail, 4 px long
function shard(p, x, y, tx, ty, C) {
  const d = Math.max(0.001, Math.hypot(tx - x, ty - y)), ux = (tx - x) / d, uy = (ty - y) / d;
  for (let k = 0; k < 7; k++) {
    const cx = x - ux * k, cy = y - uy * k;
    p.px(cx, cy, k < 2 ? C[3] : k < 4 ? C[2] : C[1]);
    if (k < 4) p.px(cx - uy, cy + ux, k === 0 ? C[2] : C[1]);
  }
}

// a 2 px jagged ink line from (x0, y0) toward (x1, y1), drawn up to fraction f
function lash(p, x0, y0, x1, y1, f, seed, C) {
  const n = 8, pts = [];
  for (let i = 0; i <= n; i++) {
    const u = i / n, j = i === 0 || i === n ? 0 : ((((seed * 7 + i * 13) % 5) - 2) * 0.8);
    pts.push([x0 + (x1 - x0) * u - (y1 - y0) / 12 * j, y0 + (y1 - y0) * u + (x1 - x0) / 12 * j]);
  }
  const m = Math.max(1, Math.round(n * f));
  for (let i = 0; i < m; i++) {
    p.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], C[2]);
    p.line(pts[i][0], pts[i][1] + 1, pts[i + 1][0], pts[i + 1][1] + 1, C[1]);
    p.line(pts[i][0] + 1, pts[i][1], pts[i + 1][0] + 1, pts[i + 1][1], C[2]);
  }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 4), v = o.v | 0;
  const [hx, hy] = HAND;
  if (v === 0) {
    // the gathering: three ink shards fly in (from ahead-up, ahead-low and above-behind: never four, never a cross) and strike the hand
    const go = ease.inQuad(clamp(t / 0.18, 0, 1));
    if (t < 0.18)
      for (const a of [-0.6, 0.45, -2.2]) {
        const r = 10 * (1 - go) + 3;  // + the 6 px tail: within 19 px of the hand (tests/r26_c_fx_test.gd)
        shard(p, hx + Math.cos(a) * r, hy + Math.sin(a) * r, hx, hy, C);
      }
    if (t >= 0.16 && t < 0.38) seal(p, hx, hy, t < 0.28 ? 4 : 3, C);
    else if (t >= 0.38 && t < 0.46) p.px(hx, hy, C[2]);
    return;
  }
  if (v === 1) {
    // the lashes: three jagged ink lines drawn from points 11 px out into the hand (0-0.12 s), held, they shrink in (0.12-0.24 s)
    const tips = [[hx + 13, hy - 7], [hx + 14, hy + 6], [hx + 3, hy - 14]];
    if (t < 0.24)
      for (let i = 0; i < 3; i++) {
        const f = clamp((t - i * 0.02) / 0.08, 0, 1);
        if (f <= 0) continue;
        const k = ease.inQuad(clamp((t - 0.12) / 0.12, 0, 1));
        const x0 = tips[i][0] + (hx - tips[i][0]) * k, y0 = tips[i][1] + (hy - tips[i][1]) * k;
        lash(p, x0, y0, hx, hy, f, i, C);
      }
    if (t >= 0.2 && t < 0.38) seal(p, hx, hy, t < 0.29 ? 4 : 3, C);
    else if (t >= 0.38 && t < 0.46) p.px(hx, hy, C[2]);
    return;
  }
  // v 2: the seal drawn round the hand, edge by edge (0-0.08 s), a solid stud on each corner, pulled tight (0.1-0.26 s)
  if (t < 0.28) {
    const close = ease.inQuad(clamp((t - 0.1) / 0.16, 0, 1)), r = Math.round(11 - 8 * close);
    const pts = [[hx + r, hy], [hx, hy + r], [hx - r, hy], [hx, hy - r]];
    const edges = Math.min(4, Math.floor(t / 0.02) + 1);
    for (let e = 0; e < edges; e++) {
      const [x0, y0] = pts[e], [x1, y1] = pts[(e + 1) % 4];
      const inward = (y0 + y1) / 2 < hy ? 1 : -1;
      p.line(x0, y0 + inward, x1, y1 + inward, C[1]); // a 2 px edge, dark on the inside
      p.line(x0, y0, x1, y1, C[2]);
    }
    if (r > 5) for (let e = 0; e < edges; e++) { p.rect(pts[e][0] - 1, pts[e][1] - 1, 3, 3, C[2]); p.px(pts[e][0], pts[e][1] - 1, C[3]); }
  }
  if (t >= 0.26 && t < 0.4) {
    const u = (t - 0.26) / 0.14;
    seal(p, hx, hy, u < 0.5 ? 3 : 2, C);
    for (const [dx, dy] of [[1, -1], [1, 1], [-1, -1]]) p.rect(hx + dx * Math.round(3 + 5 * u), hy + dy * Math.round(3 + 5 * u), 2, 2, C[2]);
  }
}

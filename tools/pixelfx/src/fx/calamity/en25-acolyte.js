// CALAMITY ADDITION (Run 25 lane C): the Hollow Acolyte's ward-strike. A priest of wards: when it strikes, a ward closes. Three takes (v):
// 0 a ring of small glyphs around it turning and closing in on its hand; 1 a hexagonal ward drawn edge by edge, then drawn tight;
// 2 a half ring of glyphs rising from the floor in front of it and snapping shut towards its hand. Never a centre cross, never a dotted line:
// the glyphs are solid 3x4 marks. Origin = the floor under the Acolyte's feet; faces right. Original design; core helpers only.
import { Rng, fit, smooth, clamp, ease, ngon } from "../../core/index.js";

export const meta = {
  name: "Acolyte ward strike",
  desc: "A ward closes as the Acolyte strikes: a ring of glyphs turns and closes in on its hand, then vanishes in a short flash.",
  tags: ["enemy", "ward", "glyph", "rune", "one-shot", "calamity"],
  size: [80, 72],
  origin: [36, 64],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "ground",
  // (critic, 15 Nov: its own hue, and readable at 1x) the ward's ink blue (art/palette.json ramps.soul_ink)
  options: { palette: ["#2e2742", "#4a4166", "#4666e0", "#b5b4d0"], v: 0, seed: 13 },
};

// five 3x4 glyphs (1 = ink), drawn solid
const GLYPHS = [
  ["111", "010", "010", "111"],
  ["101", "111", "101", "100"],
  ["110", "011", "110", "010"],
  ["010", "111", "001", "011"],
  ["111", "100", "111", "001"],
];
const HAND = [10, -24];

function glyph(p, x, y, g, c, edge) {
  const rows = GLYPHS[g % GLYPHS.length];
  for (let r = 0; r < 4; r++)
    for (let q = 0; q < 3; q++) if (rows[r][q] === "1") p.px(Math.round(x) - 1 + q, Math.round(y) - 2 + r, r === 0 && edge ? edge : c);
}

// a solid banded ring: 3 px thick (dark outer, mid, a bright inner edge lit at the top), every pixel drawn (no dots)
function bandRing(p, cx, cy, r, C) {
  const ri = Math.max(1, r - 3);
  for (let y = Math.floor(cy - r - 1); y <= cy + r + 1; y++)
    for (let x = Math.floor(cx - r - 1); x <= cx + r + 1; x++) {
      const d = Math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * 1.1);
      if (d > r || d < ri) continue;
      const u = (d - ri) / Math.max(0.5, r - ri);
      const top = y < cy;
      p.px(x, y, u > 0.66 ? C[1] : u > 0.33 ? C[2] : top ? C[3] : C[2]);
    }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 4), v = o.v | 0, R = new Rng(o.seed);
  if (v === 0) {
    // the ward closing: a solid banded ring round it shrinks onto its hand; four solid glyph notches ride on it; a knot when it shuts
    const close = clamp((t - 0.04) / 0.26, 0, 1);
    if (t < 0.32) {
      const r = 22 * (1 - ease.inQuad(close)) + 4 * ease.outQuad(clamp(t / 0.04, 0, 1)) * (1 - close) + 3;
      const cx = 2 + (HAND[0] - 2) * close, cy = -26 + (HAND[1] + 26) * close;
      bandRing(p, cx, cy, r, C);
      if (r > 8)
        for (let i = 0; i < 4; i++) {
          const a = (i / 4) * Math.PI * 2 + 0.6 + t * 4;
          glyph(p, cx + Math.cos(a) * (r - 1.5), cy + Math.sin(a) * (r - 1.5) / 1.1, i * 2, C[3], C[3]);
        }
    }
    if (t >= 0.3 && t < 0.46) {
      const u = (t - 0.3) / 0.16, r = 4 * (1 - u) + 1;
      p.disc(HAND[0], HAND[1], r + 0.5, C[2], 1);
      p.disc(HAND[0], HAND[1], r * 0.5, C[3], 1);
    }
    return;
  }
  const close = clamp((t - 0.12) / 0.22, 0, 1), done = t > 0.34;
  if (v === 0 || v === 2) {
    const n = v === 0 ? 8 : 5;
    for (let i = 0; i < n; i++) {
      const appear = clamp((t - i * 0.012) / 0.08, 0, 1);
      if (appear <= 0 || done) continue;
      let a, r, cx, cy;
      if (v === 0) {
        a = (i / n) * Math.PI * 2 + t * 5;
        r = 22 * (1 - ease.inQuad(close)) + 2;
        cx = 2 + HAND[0] * close; cy = -26 + (HAND[1] + 26) * close;
        const x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r * 0.9;
        glyph(p, x, y, i + R.int(0, 4), appear < 1 ? C[1] : C[2], C[3]);
      } else {
        a = -Math.PI * 0.5 + ((i + 0.5) / n - 0.5) * Math.PI * 1.1; // a half ring in front
        const rise = ease.outQuad(appear) * 10;
        r = 20 * (1 - ease.inQuad(close)) + 2;
        const x = HAND[0] + 6 + Math.cos(a + Math.PI / 2) * r, y = -4 - rise * (1 - close) + (HAND[1] + 4) * close + Math.sin(a + Math.PI / 2) * r * 0.25;
        glyph(p, x, y, i * 2 + 1, C[2], C[3]);
      }
    }
  }
  if (v === 1 && !done) {
    // the hex: drawn edge by edge (0..0.12 s), then pulled tight onto the hand; 1 px, lit top edges
    const r = 24 * (1 - ease.inQuad(close)) + 3, cx = 2 + (HAND[0] - 2) * close, cy = -28 + (HAND[1] + 28) * close;
    const pts = ngon(cx, cy, r, 6, t * 2.5);
    const edges = Math.min(6, Math.floor(t / 0.02) + 1);
    for (let e = 0; e < edges; e++) {
      const [x0, y0] = pts[e], [x1, y1] = pts[(e + 1) % 6];
      p.line(x0, y0, x1, y1, y0 + y1 < 2 * cy ? C[3] : C[2]);
    }
    for (let e = 0; e < edges; e++) p.disc(pts[e][0], pts[e][1], 1.2, C[1], 1);
  }
  if (t > 0.32 && t < 0.46) {
    // the ward shuts on the hand: a short bright knot, then three sparks thrown off (no cross: diagonal only)
    const u = (t - 0.32) / 0.14, r = 3.5 * (1 - u);
    p.disc(HAND[0], HAND[1], r + 0.5, C[2], 1);
    p.disc(HAND[0], HAND[1], r * 0.55, C[3], 1);
    for (const [dx, dy] of [[1, -1], [1, 1], [-1, -1]]) p.px(HAND[0] + dx * (3 + 6 * u), HAND[1] + dy * (3 + 6 * u), C[2]);
  }
  if (t >= 0.46 && t < 0.56) // a last ember on the hand
    p.px(HAND[0], HAND[1], C[1]);
}

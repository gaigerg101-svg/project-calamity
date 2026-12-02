import { ease, fit, rand, seg, smooth } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the Blood path's finisher for the sword. A small fork written for a 48 px hero from the idea of
// pixelfx shadow/life-steal (red motes that gather and fly back into the caster); the library effect is 184x100 px and 2.2 s, a finisher is under
// 0.7 s and reads at 64-112 px. A crimson crescent is torn forward off the blade, throws drops that fall and splat, breaks into red motes and the
// motes fly back into the hero's chest (the life steal). The origin is the hero's feet 8 px ahead of him; he stands at x = -8 and the cut goes right.
// `grow` (1.0 at tier 4 up to 1.6 at tier 8) makes the cut taller and longer and adds motes: baked, never scaled at run time.
export const meta = {
  name: "Path: Blood finisher",
  desc: "A crescent of blood torn forward off the sword, drops that fall and splat, then motes that fly back into the hero.",
  tags: ["finisher", "melee", "blood", "shadow", "life-steal", "one-shot", "path"],
  size: [170, 120],
  origin: [30, 110],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#4e1030", "#4e1030", "#9a1d3c", "#9a1d3c", "#e0314a", "#e0314a", "#ff7a66", "#f8f2e0"], grow: 1, seed: 7 },
};

const G = 560;
const CUT_T = 0.24;
const c01 = (x) => (x < 0 ? 0 : x > 1 ? 1 : x);

export function draw(p, t, o) {
  const C = fit(o.palette, 8), g = o.grow, sg = Math.sqrt(g);
  const x0 = 12, reach = 50 * sg, H0 = 21 * g, cy = -24, bulge = 7 + 4 * g;
  const u = ease.outQuart(seg(t, 0, CUT_T)), cx = x0 + reach * u;
  const brk = smooth(0.2, 0.38, t); // the crescent breaks up into motes
  const tk = 7.4 * sg * (1 - smooth(0.14, 0.4, t)) + 1; // it thins out as it goes
  const H = H0 * (1 - 0.45 * brk);

  // the smear it leaves on the ground: a solid crimson stripe that dries and shrinks back
  if (u > 0.04 && t < 0.5) {
    const dry = smooth(0.26, 0.5, t), xe = Math.round(cx - 1), xs = Math.round(x0 + dry * (xe - x0) * 0.9);
    for (let x = xs; x < xe; x++) {
      p.px(x, -1, dry < 0.5 ? C[3] : C[2]);
      if (dry < 0.3 && (x - xs) % 3 !== 2) p.px(x, -2, C[2]);
    }
  }

  // the crescent: a bright leading edge and a darker body behind it, thicker in the middle
  if (tk > 1.2) {
    const young = t < 0.1;
    for (let y = -Math.round(H); y <= Math.round(H); y++) {
      const v = y / H, lead = cx + bulge * (1 - v * v) - Math.abs(v) * 2 * (1 - u), th = tk * (1 - Math.pow(Math.abs(v), 1.3));
      if (th < 0.6) continue;
      for (let x = Math.round(lead - th); x <= Math.round(lead); x++) {
        const d = lead - x, edge = Math.abs(v) > 0.8;
        let c = d < 1.1 ? (young ? C[7] : C[6]) : d < 2.6 ? C[5] : d < 4.2 ? C[3] : C[2];
        if (edge && c === C[5]) c = C[3];
        p.px(x, cy + y, c);
      }
    }
    // the white hot flash where the blade left
    if (t < 0.1) {
      const fa = 1 - t / 0.1;
      p.line(x0 + 2, cy - 8 * fa - 3, x0 + 2, cy + 8 * fa + 3, C[7]);
      p.line(x0 + 1, cy - 4 * fa, x0 + 1, cy + 4 * fa, C[5]);
      p.line(x0 + 3, cy - 4 * fa, x0 + 3, cy + 4 * fa, C[5]);
    }
  }

  // drops thrown off the cut: a ballistic arc each, then a splat on the ground
  const n = Math.round(14 * sg + 2);
  for (let i = 0; i < n; i++) {
    const ts = 0.02 + 0.22 * rand(o.seed, i, 1), age = t - ts;
    if (age < 0) continue;
    const us = ease.outQuart(seg(ts, 0, CUT_T)), sx = x0 + reach * us + bulge * 0.5, sy = cy + (rand(o.seed, i, 2) - 0.5) * 1.7 * H0;
    const vx = 24 + 62 * rand(o.seed, i, 3), vy = -(30 + 66 * rand(o.seed, i, 4)), big = rand(o.seed, i, 5) < 0.55;
    const x = sx + vx * age, y = sy + vy * age + 0.5 * G * age * age;
    const tl = (-vy + Math.sqrt(vy * vy + 2 * G * (-1 - sy))) / G; // the clock tick it reaches the ground
    if (age < tl) {
      p.px(x, y, C[5]);
      if (big) { p.px(x + 1, y, C[4]); p.px(x, y + 1, C[3]); p.px(x + 1, y + 1, C[3]); }
      p.px(x - 1, y - 1 - (age < 0.3 ? 1 : 0), C[2]);
    } else {
      const sa = age - tl;
      if (sa > 0.24) continue;
      const lx = sx + vx * tl, hw = 1 + (big ? 1 : 0), f = sa < 0.14 ? 1 : 0.5;
      for (let xx = Math.round(lx - hw); xx <= Math.round(lx + hw); xx++) p.dot(xx, -1, sa < 0.08 ? C[4] : C[3], f);
      if (sa < 0.1) { p.px(lx - hw - 1, -2, C[4]); p.px(lx + hw + 1, -2, C[3]); }
    }
  }

  // the life steal: motes break off the end of the cut and fly back into the hero's chest, slow first and fast at the end
  const hx = -7, hy = -25, m = Math.round(7 + 5 * (g - 1) / 0.6);
  for (let i = 0; i < m; i++) {
    const tm = 0.2 + 0.15 * (i / m) + 0.02 * rand(o.seed, i, 8), dur = 0.19 + 0.04 * rand(o.seed, i, 9), k = (t - tm) / dur;
    if (k < 0 || k > 1) continue;
    const v0 = (rand(o.seed, i, 11) - 0.5) * 1.6, sx = x0 + reach + bulge * (1 - v0 * v0) - 3, sy = cy + v0 * H0 * 0.85;
    const mx = (sx + hx) / 2 + 6, my = Math.min(sy, hy) - 7 - 7 * rand(o.seed, i, 12);
    const pos = (kk) => {
      const e = ease.inQuad(c01(kk)), a = (1 - e) * (1 - e), b = 2 * (1 - e) * e, c = e * e;
      return [a * sx + b * mx + c * hx, a * sy + b * my + c * hy];
    };
    for (let s = 4; s >= 1; s--) {
      const [tx, ty] = pos(k - s * 0.06);
      p.px(tx, ty, s > 2 ? C[2] : C[4]);
    }
    const [x, y] = pos(k);
    p.px(x, y, C[7]); p.px(x + 1, y, C[6]); p.px(x, y + 1, C[5]); p.px(x + 1, y + 1, C[4]);
  }
  // the glint where they arrive
  if (t > 0.34 && t < 0.62) {
    const pulse = Math.sin(Math.PI * seg(t, 0.34, 0.62)), r = Math.round(1 + 3 * pulse);
    p.px(hx, hy, C[7]);
    for (let i = 1; i <= r; i++) { p.px(hx - i, hy, i > 2 ? C[4] : C[6]); p.px(hx + i, hy, i > 2 ? C[4] : C[6]); p.px(hx, hy - i, i > 2 ? C[4] : C[6]); p.px(hx, hy + i, i > 2 ? C[4] : C[6]); }
  }
}

import { ease, fit, rand, seg, smooth, sparkle, TAU, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the Starfall path's finisher for magic. A small fork written for a 48 px hero from the idea of
// pixelfx arcane/star-fall (stars streaking down onto the ground). The library effect is large and lasts seconds; a finisher is under 0.7 s. A few
// stars fall one after another onto the ground in front of the hero, each with a short tail and a ring burst where it lands, the last one the
// biggest. The origin is the hero's feet 8 px ahead of him.
// `grow` (1.0 at tier 4 up to 1.6 at tier 8) adds stars (3, 3, 4, 4, 5) and widens the field: baked, never scaled at run time.
export const meta = {
  name: "Path: Starfall finisher",
  desc: "Stars streak down one after another onto the ground ahead of the hero, a ring burst and a twinkle where each lands.",
  tags: ["finisher", "magic", "arcane", "star", "meteor", "one-shot", "path"],
  size: [170, 120],
  origin: [30, 110],
  duration: 0.66,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], grow: 1, seed: 31 },
};

const FALL = 0.16;

export function draw(p, t, o) {
  const C = fit(o.palette, 8), g = o.grow, sg = Math.sqrt(g);
  const n = 3 + Math.round((g - 1) / 0.3), span = 40 * g, x00 = 30;
  for (let i = 0; i < n; i++) {
    const last = i === n - 1, big = last ? 1.4 : 1;
    const xl = x00 + (n === 1 ? 0 : span * i / (n - 1)) + (rand(o.seed, i, 1) - 0.5) * 6, tl = 0.1 + i * 0.07 + (last ? 0.03 : 0);
    const ts = tl - FALL, age = t - tl;
    const dxs = -20 - 6 * rand(o.seed, i, 2), top = 78 + 10 * rand(o.seed, i, 3);
    if (t >= ts && t < tl) {
      // falling: head on the line from the sky to the landing point, speeding up; a tail of dots behind it
      const k = ease.inQuad(seg(t, ts, tl));
      const at = (kk) => [xl + dxs * (1 - kk), -top * (1 - kk)];
      const [hx0, hy0] = at(k), [tx0, ty0] = at(Math.max(0, k - 0.42)), nst = 26;
      for (let s = nst; s >= 0; s--) {
        const u = s / nst, qx = hx0 + (tx0 - hx0) * u, qy = hy0 + (ty0 - hy0) * u, col = u < 0.2 ? C[6] : u < 0.45 ? C[3] : u < 0.75 ? C[2] : C[1];
        p.px(qx, qy, col);
        if (u < 0.55) p.px(qx + 1, qy, col);
        if (u < 0.25) p.px(qx - 1, qy, C[3]);
      }
      const [x, y] = at(k), r = last ? 3 : 2;
      for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
        if (Math.abs(dx) + Math.abs(dy) > r + (last ? 1 : 0)) continue;
        p.px(x + dx, y + dy, Math.abs(dx) + Math.abs(dy) === 0 ? WHITE : Math.abs(dx) + Math.abs(dy) < 2 ? C[6] : C[5]);
      }
      p.px(x, y - r - 1, C[4]); p.px(x, y + r + 1, C[4]); p.px(x - r - 1, y, C[4]); p.px(x + r + 1, y, C[4]);
    } else if (age >= 0 && age < 0.3) {
      // landed: a flat ring bursts outward, sparks leap, a twinkle stays a moment
      const kb = ease.outQuart(seg(age, 0, 0.14)), R = (9 + 5 * (g - 1)) * big * kb, RY = Math.max(1, R * 0.3);
      if (age < 0.2) {
        const steps = Math.max(24, Math.round(R * 9));
        for (let s = 0; s < steps; s++) {
          const a = (s / steps) * TAU;
          p.px(xl + R * Math.cos(a), -1 + RY * Math.sin(a), age < 0.07 ? C[6] : age < 0.13 ? C[5] : C[2]);
        }
      }
      if (age < 0.09) { const fl = Math.round((last ? 16 : 11) * (1 - age / 0.09)); for (let y = 0; y > -fl; y--) { p.px(xl, y, y > -fl * 0.5 ? WHITE : C[6]); if (y > -fl * 0.6) { p.px(xl - 1, y, C[5]); p.px(xl + 1, y, C[5]); } } }
      for (let s = 0; s < 6; s++) {
        const vx = (rand(o.seed, i, s + 10) - 0.5) * 2 * 80 * big, vy = -(30 + 70 * rand(o.seed, i, s + 20)), sa = age;
        const x = xl + vx * sa, y = -1 + vy * sa + 0.5 * 560 * sa * sa;
        if (y < -1 && sa < 0.25) p.px(x, y, sa < 0.1 ? C[6] : C[4]);
      }
      if (age > 0.04 && age < 0.26) {
        const tw = 1 - Math.abs((age - 0.04) / 0.22 * 2 - 1), arm = Math.round((3 + (last ? 3 : 0)) * tw);
        if (arm > 0) sparkle(p, xl, -4, arm, C[6], C[3], 0.5);
      }
    }
  }
}

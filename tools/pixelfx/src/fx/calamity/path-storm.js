import { bolt, ease, fit, rand, rng, seg, smooth, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the Storm path's finisher for magic. A small fork written for a 48 px hero from the idea of
// pixelfx lightning/zap-hit (a strike that jumps along the ground and sparks) and lightning/lightning-strike (a bolt from above). The library zap is
// 184+ px and over a second; a finisher is under 0.7 s. A jagged bolt hits the ground 46 px in front of the hero, re-struck every other frame,
// with a white flash and arcs that crawl along the ground to both sides, then sparks. The origin is the hero's feet 8 px ahead of him.
// `grow` (1.0 at tier 4 up to 1.6 at tier 8) makes the arcs longer, adds forks and, from 1.3, a second and third bolt: baked, never scaled at run time.
export const meta = {
  name: "Path: Storm finisher",
  desc: "A bolt strikes the ground ahead of the hero, a white flash, arcs crawl along the ground and sparks fly.",
  tags: ["finisher", "magic", "lightning", "storm", "strike", "one-shot", "path"],
  size: [170, 120],
  origin: [30, 110],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#2e2273", "#4666e0", "#4666e0", "#8f80f0", "#d0c8ff", "#f8f2e0", "#f8f2e0"], grow: 1, seed: 21 },
};

function strike(p, C, o, sx, k, delay, top) {
  const g1 = o.grow;
  const fr = Math.floor((k - delay) * 30 + 1e-6);
  if (fr < 0 || fr > 6) return;
  const r = rng(o.seed, Math.floor(fr / 2), Math.round(sx));
  const pts = bolt(r, sx + 7, -top, sx, 0, { jag: 0.2, depth: 4 }).map(([x, y]) => [Math.round(x), Math.round(y)]);
  const fade = fr >= 5;
  for (let i = 0; i < pts.length - 1; i++) {
    const [x0, y0] = pts[i], [x1, y1] = pts[i + 1];
    if (!fade) { p.line(x0 - 2, y0, x1 - 2, y1, C[2]); p.line(x0 + 2, y0, x1 + 2, y1, C[2]); if (g1 >= 1.1) { p.line(x0 - 3, y0, x1 - 3, y1, C[1]); p.line(x0 + 3, y0, x1 + 3, y1, C[1]); } }
    p.line(x0 - 1, y0, x1 - 1, y1, fade ? C[2] : C[4]);
    p.line(x0 + 1, y0, x1 + 1, y1, fade ? C[2] : C[4]);
    p.line(x0, y0, x1, y1, fr < 3 ? WHITE : C[5]);
  }
  // two forks off the middle
  if (!fade) {
    const nf = g1 >= 1.1 ? (g1 >= 1.4 ? 4 : 3) : 2;
    for (let f = 0; f < nf; f++) {
      const q = pts[Math.round(pts.length * (0.3 + 0.18 * f))], dir = f % 2 ? 1 : -1;
      const fp = bolt(r, q[0], q[1], q[0] + dir * (14 + 6 * rand(o.seed, fr, f)), q[1] + 12 + 8 * rand(o.seed, fr, f + 5), { jag: 0.25, depth: 3 });
      for (let i = 0; i < fp.length - 1; i++) p.line(Math.round(fp[i][0]), Math.round(fp[i][1]), Math.round(fp[i + 1][0]), Math.round(fp[i + 1][1]), C[5]);
    }
  }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), g = o.grow, fr = Math.floor(t * 30 + 1e-6);
  const sx = 46, L = 22 * g;

  // the scorch on the ground
  const sc = (1 - smooth(0.25, 0.58, t)) * smooth(0.02, 0.06, t);
  if (sc > 0) for (let x = sx - 10; x <= sx + 10; x++) { const e = 1 - Math.pow((x - sx) / 10.5, 2); if (e > 0) p.dot(x, -Math.round(2 * e), C[0], sc); }

  // the bolt(s): the main one, then a second and third beside it from 1.3 up
  strike(p, C, o, sx, t, 0, 78);
  if (g >= 1.28) strike(p, C, o, sx - 17, t, 0.07, 66);
  if (g >= 1.5) strike(p, C, o, sx + 18, t, 0.1, 62);

  // arcs crawling along the ground from the strike, both sides, re-struck every other frame
  const arcs = g >= 1.1 ? (g >= 1.4 ? 4 : 3) : 2;
  for (let side = -1; side <= 1; side += 2) {
    for (let a = 0; a < arcs; a++) {
      const t0 = 0.03 + 0.03 * a;
      if (t < t0 || t > t0 + 0.26) continue;
      const k = (t - t0) / 0.26, reach = L * (0.7 + 0.3 * rand(o.seed, a, side + 9)) * ease.outQuart(Math.min(1, k * 2.2)) * (1 - 0.5 * smooth(0.7, 1, k));
      const r = rng(o.seed, a, side, Math.floor(fr / 2));
      let px = sx, py = -1 - a * 2;
      const n = Math.max(2, Math.round(reach / 3));
      for (let i = 1; i <= n; i++) {
        const nx = sx + side * (reach * i / n), ny = -1 - a * 2 - Math.round(r.next() * 4);
        p.line(px, py, nx, ny, k > 0.55 ? C[3] : C[5]);
        if (k < 0.5) p.px(nx, ny, WHITE);
        px = nx; py = ny;
      }
    }
  }

  // the white flash at the point of the strike
  if (t < 0.12) {
    const k = 1 - t / 0.12, w = Math.round(3 + 10 * k);
    for (let y = 0; y >= -3; y--) for (let x = -w; x <= w; x++) {
      if (Math.abs(x) > w * (1 - Math.abs(y) / 4)) continue;
      p.px(sx + x, y, k > 0.5 ? WHITE : C[5]);
    }
  }

  // sparks flying off the strike
  for (let i = 0; i < 10; i++) {
    const age = t - 0.02 - 0.05 * rand(o.seed, i, 3), life = 0.22 + 0.12 * rand(o.seed, i, 4);
    if (age < 0 || age > life) continue;
    const vx = (rand(o.seed, i, 5) - 0.5) * 2 * 110, vy = -(40 + 90 * rand(o.seed, i, 6)), x = sx + vx * age, y = -2 + vy * age + 0.5 * 620 * age * age;
    if (y > -1) continue;
    p.px(x, y, age < life * 0.6 ? WHITE : C[4]);
    if (age < life * 0.3) p.px(x - Math.sign(vx), y + 1, C[3]);
  }
}

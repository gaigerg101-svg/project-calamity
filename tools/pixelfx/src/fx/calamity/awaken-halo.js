// CALAMITY ADDITION (Run 03 A1). The one-shot that marks an awakening step on the hero: a ring of Ichor gold forms over the head (a
// shortened, one-shot take on holy/halo: the same ring, running glint and sifting dust, but it rises, holds for a beat and dithers away
// so the sheet ends empty). Origin = the floor point under the hero's feet (the ring sits 46 px up, over a 48 px hero's head).
// Original design from the library's holy/halo; uses only core helpers from pixelfx.
import { fit, sparkle, TAU, WHITE, Rng, ease, clamp } from "../../core/index.js";
import { GOLD } from "../holy/_lib.js";

export const meta = {
  name: "Awaken halo",
  desc: "A gold ring rises over the head, a glint runs round it, dust sifts down, then the ring dithers away.",
  tags: ["holy", "halo", "awaken", "buff", "one-shot", "calamity"],
  size: [56, 80],
  origin: [28, 70],
  duration: 0.9,
  loop: false,
  fps: 20,
  bg: "ground",
  options: { palette: GOLD, seed: 11 },
};

const RX = 9.5, RY = 2.6;
const apart = (a, b) => Math.abs(((a - b + Math.PI) % TAU + TAU) % TAU - Math.PI);

export function draw(p, t, o) {
  const C = fit(o.palette, 8), T = meta.duration, u = t / T;
  const rise = ease.outQuart(clamp(u / 0.22, 0, 1)), fade = clamp((u - 0.62) / 0.38, 0, 1);
  const alpha = 1 - fade, rx = RX * (0.45 + 0.55 * rise), y0 = -46 + (1 - rise) * 7 - (fade > 0 ? fade * 3 : 0);
  const gl = Math.PI / 2 + u * TAU * 1.3; // the glint runs round once and a bit
  for (let j = 0, n = 92; j < n; j++) {
    const g = (j / n) * TAU, x = Math.cos(g) * rx, y = y0 + Math.sin(g) * RY, near = Math.sin(g) >= 0;
    const shimmer = Math.sin(g * 3 - u * TAU * 2) > 0.7, hot = apart(g, gl) < 0.3;
    if (near) {
      p.dot(x, y, hot || shimmer ? WHITE : C[6], alpha);
      p.dot(x, y + 1, hot ? C[6] : C[4], alpha);
    } else p.dot(x, y, hot ? WHITE : shimmer ? C[6] : C[5], 0.9 * alpha);
  }
  const gx = Math.cos(gl) * rx, gy = y0 + Math.sin(gl) * RY;
  if (Math.sin(gl) > -0.2 && alpha > 0.3) sparkle(p, gx, gy + 0.5, 1.5 + 2.5 * Math.max(0, Math.sin(gl)), WHITE, C[6], 0.45 * alpha);
  // dust sifting down off the ring, each grain born at a random moment of the first 60 percent and falling for 0.35 s
  const R = new Rng(o.seed);
  for (let k = 0; k < 18; k++) {
    const born = R.range(0.04, 0.6) * T, g = R.range(0, TAU), life = R.range(0.28, 0.4), age = t - born;
    const dx = R.range(0.8, 1), fall = R.range(7, 14), wob = R.range(0, TAU);
    if (age < 0 || age > life) continue;
    const v = age / life, x = Math.cos(g) * RX * dx + Math.sin(v * 5 + wob) * 1.2, y = -46 + Math.sin(g) * RY + 1 + v * fall;
    const tw = 0.6 + 0.4 * Math.sin(age * 40 + g * 7), kk = Math.sin(v * Math.PI) * tw;
    p.dot(x, y, tw > 0.85 ? WHITE : C[6], Math.min(1, kk * 1.5));
  }
}

import { fit } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Night 02 B3, lane B), in the manner of moves/holy-smite's hand and holy/smite: a bolt of holy light bursts
// from an open palm along +x: a white diamond core, a fan of five rays that lengthen then shorten, a ring of light that rushes out
// ahead of the hand, sparks. Desire's teleport strike draws it at her palm on the first active frame. 10 frames at 30 fps.
export const meta = {
  name: "World palm light",
  desc: "A palm of holy light thrust forward: a white core, a fan of rays and a ring rushing out.",
  tags: ["holy", "light", "strike", "melee", "directional", "one-shot"],
  size: [96, 64],
  origin: [10, 32],
  duration: 1 / 3,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0"], seed: 2 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), u = t / meta.duration, e = 1 - (1 - Math.min(1, u * 1.6)) ** 3;
  // the rays: fat at the root, a hair at the tip; the long middle one first
  const rays = [[0, 70, 5], [-0.3, 52, 4], [0.3, 52, 4], [-0.62, 34, 3], [0.62, 34, 3]];
  for (const [a, L, w] of rays) {
    const len = L * e * (u > 0.6 ? 1 - (u - 0.6) / 0.4 : 1), c = Math.cos(a), s = Math.sin(a);
    if (len < 2) continue;
    for (let d = 0; d <= len; d += 0.5) {
      const k = d / len, hw = w * (1 - k) ** 1.4 * (u > 0.5 ? 1 - (u - 0.5) * 1.4 : 1);
      const col = k < 0.25 ? C[4] : k < 0.55 ? C[3] : k < 0.85 ? C[2] : C[1];
      for (let off = -hw; off <= hw; off += 0.5) q.px(d * c - off * s, d * s + off * c, col);
    }
  }
  // the ring of light rushing out ahead of the palm
  if (u > 0.08 && u < 0.85) {
    const r = 6 + 34 * Math.sqrt((u - 0.08) / 0.77), cx = 4 + 20 * (u - 0.08) / 0.77;
    q.arc(cx, 0, r, u < 0.4 ? 2 : 1, -1.15, 1.15, u < 0.3 ? C[4] : C[3]);
  }
  // the core: a white diamond that shrinks
  const r = Math.max(0, 6 * (1 - u * 1.2));
  for (let y = -r; y <= r; y += 0.5) for (let x = -r; x <= r; x += 0.5) if (Math.abs(x) + Math.abs(y) <= r) q.px(x + 1, y, Math.abs(x) + Math.abs(y) < r * 0.55 ? C[4] : C[3]);
  // a few sparks thrown forward
  for (let i = 0; i < 7; i++) {
    const a = (i - 3) * 0.28, sp = 30 + 44 * ((i * 37) % 7) / 7, d = sp * u * 1.4;
    if (u < 0.75 && d > 6) q.px(Math.cos(a) * d, Math.sin(a) * d + (i % 2 ? 1 : -1) * u * 3, i % 3 ? C[3] : C[4]);
  }
}

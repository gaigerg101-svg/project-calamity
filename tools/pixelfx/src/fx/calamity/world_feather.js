import { fit } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Night 02 B3, lane B), in the manner of holy/feather-burst: ONE feather in flight, pointing +x (the game picks the
// pre-rendered angle row nearest its heading and mirrors for the other side). A white quill, a pale vane that is widest a little past
// the middle and ends in a point, a gold edge on the lower side, and a glint that runs along it (4 frames at 15 fps, a seamless loop).
export const meta = {
  name: "World feather",
  desc: "A single holy feather in flight: a quill, a pointed vane, a glint that runs along it.",
  tags: ["holy", "feather", "projectile", "directional", "loop"],
  size: [32, 14],
  origin: [4, 7],
  duration: 4 / 15,
  loop: true,
  fps: 15,
  bg: "ground",
  options: { palette: ["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0"], seed: 1 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), L = 24, ph = t / meta.duration;
  const bend = (k) => 1.1 * Math.sin(k * Math.PI);  // the quill bows a little: a feather is never ruler straight
  // the vane: a slim leaf, widest a little past the middle, a pale top half, a warmer lower half and a gold edge under it
  for (let x = 0; x <= L; x += 0.5) {
    const k = x / L, w = k < 0.5 ? 2.3 * Math.sin((k / 0.5) * Math.PI * 0.5) : 2.3 * (1 - (k - 0.5) / 0.5) ** 0.8;
    for (let y = -w; y <= w + 0.01; y += 0.5) {
      const lower = y > 0.3, edge = y > w - 0.7;
      q.px(x, y - bend(k), edge && lower ? C[2] : lower ? C[3] : C[4]);
    }
  }
  // the quill, a little longer than the vane at the tail, with a barb notch near the tip
  for (let x = -3; x <= L - 3; x += 0.5) q.px(x, -bend(Math.max(0, x) / L), C[4]);
  q.px(L * 0.72, -bend(0.72) - 2.6, C[4]);
  q.px(L * 0.62, -bend(0.62) + 2.9, C[2]);
  // the glint
  const gx = ((ph * (L + 6)) % (L + 6)) - 3;
  q.px(gx, -bend(Math.max(0, gx) / L) - 1, C[4]);
  q.px(gx + 1, -bend(Math.max(0, gx + 1) / L) - 1, C[4]);
}

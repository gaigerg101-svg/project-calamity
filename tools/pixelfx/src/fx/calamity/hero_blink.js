import { fit } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ADDITION (Night 02 A4, lane A): a copy of lane B's world_blink.js resized for Morcant (about 50 px tall, Umbra ramp through `palette`), the light
// of his blink strike. Original (lane B) note follows. In the manner of arcane/blink-out and arcane/blink-in WITHOUT the stand-in character (the
// game's own drawing of Desire dithers away and back by itself): the light of the blink. `dir: "out"` = a ring of light on the floor, a
// tall figure-shaped slit of light that squeezes into a line, then pops into sparks; `dir: "in"` = the sparks spiral in to the line, the
// line opens to a figure-shaped glow and cools. 12 frames at 30 fps. The origin is his feet, centre.
export const meta = {
  name: "Hero blink",
  desc: "The light of a blink: sparks, a tall slit of light that squeezes to a line (out) or opens from one (in), a ring on the floor.",
  tags: ["arcane", "blink", "teleport", "light", "one-shot", "calamity"],
  size: [64, 76],
  origin: [32, 68],
  duration: 0.27,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], dir: "out", seed: 5 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), D = meta.duration;
  const u = o.dir === "in" ? 1 - t / D : t / D;  // `in` plays the same picture backwards
  const open = o.dir === "in" ? t / D : 1 - t / D;
  // the slit: a figure-shaped column (wide at the shoulders) that squeezes from full width to a one pixel line, tallest at the start
  const H = 50, w = Math.max(0.4, 5.0 * (1 - u) ** 1.3);
  if (u < 0.82) {
    for (let y = 0; y < H; y++) {
      const k = y / H, shape = 0.55 + 0.45 * Math.sin(Math.min(1, k * 1.25) * Math.PI * 0.95), ww = Math.round(w * shape);
      for (let x = -ww; x <= ww; x++) {
        const edge = Math.abs(x) >= ww - 0.5;
        q.px(x, -y - 2, edge ? C[3] : ((x + y) & 1) && Math.abs(x) > ww * 0.45 ? C[2] : C[4]);
      }
    }
  }
  // the white flash at the turning point
  if (u > 0.18 && u < 0.5) q.disc(0, -28, 5 * Math.sin(((u - 0.18) / 0.32) * Math.PI), C[4], 1);
  // the ring on the floor
  const rr = 7 + 14 * (o.dir === "in" ? open : u);
  q.ellipse(0, 0, rr, 3, u < 0.5 ? C[4] : C[2]);
  if (u > 0.3) q.ellipse(0, 0, rr * 0.55, 1.6, C[3]);
  // sparks: thrown out (out) or drawn in (in), each along its own line from the middle of her
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2 + 0.4 * (i % 3), reach = 14 + 14 * ((i * 29) % 7) / 7;
    const s = o.dir === "in" ? 1 - Math.min(1, (1 - u) * 1.15) : Math.min(1, Math.max(0, (u - 0.3) * 1.5));
    if (s <= 0 || s >= 1) continue;
    const d = reach * s * (o.dir === "in" ? 1 : 1.1);
    q.px(Math.cos(a) * d, -28 + Math.sin(a) * d * 1.3, s < 0.5 ? C[4] : C[3]);
  }
}

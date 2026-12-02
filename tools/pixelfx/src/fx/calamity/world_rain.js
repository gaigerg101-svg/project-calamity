// The rain recipe (depth layers of two-tone streaks) is adapted from Sprite Fusion's open-source rain
// (https://www.spritefusion.com/pixel-art-vfx/rain), MIT License, Copyright (c) 2026 Hugo Duprez.
import { fit, rand, wrap } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY FORK (Night 02 B1b, lane B): weather/rain as one TILE for the rain room. 128 x 320 (the lint's frame cap), 20 frames
// at 30 fps = a 2/3 s loop in which every streak falls once. The tile repeats across the screen (streaks wrap sideways, so
// the join is seamless), the game puts several copies side by side on different frames. Vertically the field repeats along
// the line of the fall: a tile placed below at x + slant * 320 (a whole number for slant -0.125, -0.25, -0.5) continues every
// streak that left the one above (each streak is also drawn one tile up, shifted back along its line). Only streaks: the floor, the splashes,
// the puddles and the mist are other things (the room drops a splash where a drop really lands). `slant` is the sideways lean
// (dx per dy, negative = falling to the left): the game has three pre-rendered leans and mirrors them for the other wind.
// `layer`: "far" (thin dim drops, behind the world) or "near" (long bright streaks, in front of it).
export const meta = {
  name: "World rain",
  desc: "A tile of slanted rain: far drops are thin dim dashes, near ones long two-tone streaks with a bright head.",
  tags: ["weather", "rain", "storm", "ambient", "loop", "tile"],
  size: [128, 320],
  origin: [0, 0],
  duration: 2 / 3,
  loop: true,
  fps: 30,
  bg: "sky",
  options: {
    palette: ["#1a1526", "#2e2742", "#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"],
    slant: -0.25,
    layer: "far",
    density: 1,
    seed: 4,
  },
};

const W = 128, H = 320, D = 2 / 3;
// n streaks, len (px), colours (tail, body, head as palette indexes), speed (falls a loop: a whole number)
const FAR = [
  { n: 22, len: 5, col: [1, 2, 3], m: 1 },
  { n: 12, len: 8, col: [2, 3, 3], m: 1 },
];
const NEAR = [
  { n: 8, len: 15, col: [3, 4, 5], m: 1 },
  { n: 5, len: 10, col: [2, 4, 4], m: 1 },
];

export function draw(p, t, o) {
  t = Math.round(t * 3e4) / 3e4;
  const q = clip(p, meta), C = fit(o.palette, 6), s = o.slant, hyp = Math.hypot(s, 1), ux = s / hyp, uy = 1 / hyp;
  const layers = o.layer === "near" ? NEAR : FAR;
  layers.forEach((Ly, L) => {
    const sd = o.seed * 7 + L + (o.layer === "near" ? 50 : 0), n = Math.max(1, Math.round(Ly.n * o.density));
    for (let i = 0; i < n; i++) {
      const u = (((t / D) * Ly.m + rand(sd, i, 2)) % 1 + 1) % 1, headY = -Ly.len + u * (H + Ly.len * 2);
      const x0 = rand(sd, i, 1) * W, hx = x0 + s * headY;
      // the head, then the body, then the tail, up the line of the fall; one copy a tile up and one a tile across (wrapped)
      for (const dy of [0, -H]) {
        for (const wx of [-W, 0, W]) {
          const y = headY + dy, x = wrap(hx + s * dy, W) + wx;
          if (Ly.len <= 2) {
            q.dot(x, y, C[Ly.col[2]]);
            q.dot(x - ux, y - uy, C[Ly.col[1]]);
          } else {
            q.line(x - ux * Ly.len, y - uy * Ly.len, x - ux * Ly.len * 0.5, y - uy * Ly.len * 0.5, C[Ly.col[0]]);
            q.line(x - ux * Ly.len * 0.5, y - uy * Ly.len * 0.5, x - ux, y - uy, C[Ly.col[1]]);
            q.dot(x, y, C[Ly.col[2]]);
          }
        }
      }
    }
  });
}

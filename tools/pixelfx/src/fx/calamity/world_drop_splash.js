// The crown of a rain drop landing is adapted from Sprite Fusion's open-source rain
// (https://www.spritefusion.com/pixel-art-vfx/rain), MIT License, Copyright (c) 2026 Hugo Duprez.
import { fit } from "../../core/index.js";
import { clip, crown } from "../weather/_lib.js";

// CALAMITY FORK (Night 02 B1b, lane B): ONE drop landing on a floor, taken out of weather/rain's splash code (`crown`): a bright
// point, two beads, a ring that opens flat along the ground and breaks, the rebound droplets. The rain room spawns one of these
// where a drop truly hits a floor or a platform (a physics ray from the top of the screen). `size` 0..1 (small = a far drop).
export const meta = {
  name: "World drop splash",
  desc: "A single rain drop landing: a crown that opens along the ground with a couple of bright droplets thrown up.",
  tags: ["weather", "rain", "splash", "water", "one-shot"],
  size: [24, 14],
  origin: [12, 13],
  duration: 0.3,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#1a1526", "#2e2742", "#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], size: 0.7, seed: 3 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 6);
  crown(q, 0, 0, t, o.size, { hot: C[4], cool: C[3], white: C[5] }, o.seed);
}

// The branching bolt (midpoint displacement down to short segments, forks peeling off, a stepped leader that feels its way down) is
// adapted from Sprite Fusion's open-source lightning (https://www.spritefusion.com/pixel-art-vfx/lightning), MIT License,
// Copyright (c) 2026 Hugo Duprez, through weather/_lib.js `tree`.
import { Rng, fit } from "../../core/index.js";
import { clip, tree } from "../weather/_lib.js";

// CALAMITY FORK (Night 02 B1b, lane B): ONE lightning bolt for the rain room's sky, cut out of weather/storm. 7 frames at 30 fps:
// the leader reaches down in two steps, the full bolt holds two frames (the room lights the whole screen for those two), then it
// thins and dims. `dx` leans the strike (px over its 200 px fall); `seed` picks the path. The room puts it where it likes.
export const meta = {
  name: "World lightning bolt",
  desc: "A forked bolt cracks down from the cloud base: a stepped leader, two white frames, a thinning afterglow.",
  tags: ["weather", "lightning", "storm", "bolt", "one-shot"],
  size: [160, 216],
  origin: [80, 2],
  duration: 7 / 30,
  loop: false,
  fps: 30,
  bg: "sky",
  options: { palette: ["#1a1526", "#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], dx: 0, seed: 3 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), f = Math.floor(t * 30 + 1e-3);
  const reach = f === 0 ? 0.35 : f === 1 ? 0.78 : 1, hot = f >= 1 && f <= 3, thin = f >= 5;
  const paths = tree(new Rng(o.seed * 31 + 1), 0, 0, o.dx, 200, 0.26, 0.5);
  paths.forEach((path, k) => {
    const pts = path.pts, last = Math.max(1, Math.floor((pts.length - 1) * reach)), trunk = k === 0 || path.w >= 0.9;
    const core = hot ? (trunk ? C[4] : C[3]) : (f === 0 ? C[3] : C[2]);
    for (let i = 0; i < last; i++) {
      const a = pts[i], b = pts[i + 1];
      if (!b) break;
      if (thin && !trunk) continue;       // the forks go out first
      if (hot && trunk) q.line(a[0] + 1, a[1], b[0] + 1, b[1], C[2]);   // a one pixel halo beside the main channel
      q.line(a[0], a[1], b[0], b[1], f >= 6 ? C[1] : core);
    }
  });
}

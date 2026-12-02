// CALAMITY ADDITION (Run 12 lane D): the Ichor drop at a size (option k) without its glow halo. Critic b2: the 40 x 62 shard with a halo was oversized and every
// drop was the same size. The library pickups/crystal-shard (pick 10) drawn through _fit.js; same code, same licence, credits in the base file.
import * as base from "../pickups/crystal-shard.js";
import { fitDraw } from "./_fit.js";

export const meta = { ...base.meta, name: "ichor-shard", options: { ...base.meta.options, k: 0.7 } };

const noGlow = (q) => {
  const r = Object.create(q);
  r.glow = () => {};
  r.glowRing = () => {};
  return r;
};
const fitOf = (o) => ({ dur: base.meta.duration, sx: o.k, sy: o.k, t0: 0, speed: 1, grow: 0, out: 0 });

export function drawBack(p, t, o) {
  fitDraw((q, tt, oo) => base.drawBack(noGlow(q), tt, oo), p, t, o, fitOf(o));
}

export function draw(p, t, o) {
  fitDraw((q, tt, oo) => base.draw(noGlow(q), tt, oo), p, t, o, fitOf(o));
}

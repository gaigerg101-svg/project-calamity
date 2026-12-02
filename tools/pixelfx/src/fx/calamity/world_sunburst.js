import { meta as base, draw as baseDraw } from "../holy/sunburst.js";

// CALAMITY ORIGINAL (Run 03 B2, lane B): holy/sunburst as a ONE-SHOT pulse for Desire's floor sweep (the library one is a 4 s loop):
// the same picture, played through in 0.6 s. The origin is the centre of the burst.
export const meta = { ...base, name: "World sunburst", duration: 0.6, loop: false, options: { ...base.options, rays: 6 } };
export function draw(p, t, o) { return baseDraw(p, t * (base.duration / 0.6), o); }

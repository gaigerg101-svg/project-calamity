import { meta as base, draw as baseDraw } from "./world_wings.js";

// CALAMITY ORIGINAL (Run 03 B2, lane B): the looping half of world_wings (a slow beat, 1 s at 30 fps). See world_wings.js.
export const meta = { ...base, name: "World wings flap", duration: 1.0, loop: true, options: { ...base.options, part: "flap" } };
export function draw(p, t, o) { return baseDraw(p, t, { ...o, part: "flap" }); }

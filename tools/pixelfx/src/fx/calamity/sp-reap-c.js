// CALAMITY ADDITION (Run 10 C2, lane C): Reaper candidate B: calamity/path-blood (a crescent of blood torn forward off the blade,
// drops that fall, motes flying back) through _fit.js, crimson, fitted to the 0.55 s move. Same code, same licence.
import * as base from "./path-blood.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-reap-c",
  desc: "Reaper candidate C: a blood crescent torn off the blade",
  tags: ["calamity", "special", "one-shot"],
  size: [130, 92],
  origin: [24, 84],
  duration: 0.55,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options },
};

const FIT = { dur: 0.55, sx: 0.75, sy: 0.75, t0: 0.0, speed: 1.3, grow: 0.0, out: 0.18 };

export function draw(p, t, o) {
  fitDraw(base.draw, p, t, o, FIT);
}

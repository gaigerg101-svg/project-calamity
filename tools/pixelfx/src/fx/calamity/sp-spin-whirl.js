// CALAMITY ADDITION (Run 10 C2, lane C): Spin Slash (pick 23): the whirlpool as a flat crimson disc round his feet, wound fast for half a turn, with a gap where he stands. The library effect water/whirlpool drawn through _fit.js (scaled local space, remapped time,
// grow-in and a dithered fade-out): same code, same licence, credits in the base file.
import * as base from "../water/whirlpool.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-spin-whirl",
  desc: "Spin Slash (pick 23): the whirlpool as a flat crimson disc round his feet, wound fast for half a turn, with a gap where he stands",
  tags: ["calamity", "special", "one-shot"],
  size: [88, 32],
  origin: [44, 16],
  duration: 0.45,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options, ...{} },
};

const FIT = {"dur": 0.45, "sx": 0.62, "sy": 0.32, "t0": 0, "speed": 2.2, "grow": 0.08, "out": 0.18, "hole": 9};

export function draw(p, t, o) {
  fitDraw(base.draw, p, t, o, FIT);
}

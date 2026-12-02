// CALAMITY ADDITION (Run 10 C2, lane C): Reaper (pick 25): pull lines into the blade tip, crimson, half size. The library effect shadow/soul-drain drawn through _fit.js (scaled local space, remapped time,
// grow-in and a dithered fade-out): same code, same licence, credits in the base file.
import * as base from "../shadow/soul-drain.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-reap-drain",
  desc: "Reaper (pick 25): pull lines into the blade tip, crimson, half size",
  tags: ["calamity", "special", "one-shot"],
  size: [110, 64],
  origin: [22, 58],
  duration: 0.55,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options, ...{soul:['#4e1030','#9a1d3c','#ff7a66','#f8f2e0']} },
};

const FIT = {"dur": 0.55, "sx": 0.5, "sy": 0.5, "t0": 0.3, "speed": 3.5, "grow": 0.08, "out": 0.2};

export function draw(p, t, o) {
  fitDraw(base.draw, p, t, o, FIT);
}

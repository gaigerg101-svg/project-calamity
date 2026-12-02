// CALAMITY ADDITION (Run 10 C2, lane C): Void Orb (pick 28): the dark disc with its bright corona, 60 px ahead of him. The library effect shadow/eclipse drawn through _fit.js (scaled local space, remapped time,
// grow-in and a dithered fade-out): same code, same licence, credits in the base file.
import * as base from "../shadow/eclipse.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-void-eclipse",
  desc: "Void Orb (pick 28): the dark disc with its bright corona, 60 px ahead of him",
  tags: ["calamity", "special", "one-shot"],
  size: [128, 116],
  origin: [64, 58],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options, ...{pearl:['#2e2273','#5b47c9','#d0c8ff','#f8f2e0']} },
};

const FIT = {"dur": 0.6, "sx": 0.8, "sy": 0.8, "t0": 0.0, "speed": 2.5, "grow": 0.1, "out": 0.2};

export function draw(p, t, o) {
  fitDraw(base.draw, p, t, o, FIT);
}

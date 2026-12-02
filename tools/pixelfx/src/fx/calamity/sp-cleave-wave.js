// CALAMITY ADDITION (Run 10 C2, lane C): Charged Cleave (pick 24): the wave crash bursting forward from the chop, at half size, fast. The library effect water/wave-crash drawn through _fit.js (scaled local space, remapped time,
// grow-in and a dithered fade-out): same code, same licence, credits in the base file.
import * as base from "../water/wave-crash.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-cleave-wave",
  desc: "Charged Cleave (pick 24): the wave crash bursting forward from the chop, at half size, fast",
  tags: ["calamity", "special", "one-shot"],
  size: [204, 80],
  origin: [88, 72],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options, ...{} },
};

const FIT = {"dur": 0.6, "sx": 0.66, "sy": 0.56, "t0": 0.55, "speed": 3.2, "grow": 0.06, "out": 0.2};

// the base is a simulation: it is run `speed` times as fast, warmed up to t0 first, and drawn through the fit
export function create(o) {
  const impl = base.create(o);
  for (let k = 0; k < Math.round(FIT.t0 * 120); k++) impl.update(1 / 120, o);
  return {
    update(dt, oo) {
      impl.update(dt * FIT.speed, oo);
    },
    drawBack(p, t, oo) {
      if (impl.drawBack) fitDraw((q, tt, ooo) => impl.drawBack(q, tt, ooo), p, t, oo, FIT);
    },
    draw(p, t, oo) {
      fitDraw((q, tt, ooo) => impl.draw(q, tt, ooo), p, t, oo, FIT);
    },
  };
}

// CALAMITY ADDITION (Run 10 C2, lane C): Rune Pillar (pick 26): the rune circle and the rising shafts, violet, under the pointer. The library effect holy/holy-pillar drawn through _fit.js (scaled local space, remapped time,
// grow-in and a dithered fade-out): same code, same licence, credits in the base file.
import * as base from "../holy/holy-pillar.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-rune-pillar",
  desc: "Rune Pillar (pick 26): the rune circle and the rising shafts, violet, under the pointer",
  tags: ["calamity", "special", "one-shot"],
  size: [64, 104],
  origin: [32, 92],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options, ...{} },
};

const FIT = {"dur": 0.7, "sx": 0.3, "sy": 0.45, "t0": 0.2, "speed": 3.4, "grow": 0.06, "out": 0.22};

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

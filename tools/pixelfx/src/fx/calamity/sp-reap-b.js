// CALAMITY ADDITION (Run 10 C2, lane C): Reaper candidate B: melee/scythe-reap (a huge dark crescent reaping round the front, a pale
// ghostly edge, tearing into wisps) through _fit.js, crimson, fitted to the 0.55 s move. Same code, same licence.
import * as base from "../melee/scythe-reap.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "sp-reap-b",
  desc: "Reaper candidate B: the scythe-reap crescent, crimson, fast",
  tags: ["calamity", "special", "one-shot"],
  size: [120, 84],
  origin: [40, 76],
  duration: 0.55,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { ...base.meta.options },
};

const FIT = { dur: 0.55, sx: 0.6, sy: 0.6, t0: 0.0, speed: 3.6, grow: 0.0, out: 0.18 };

// the base is a simulation: run `speed` times as fast and drawn through the fit (its stock character is never drawn: no actor is passed)
export function create(o) {
  const impl = base.create(o);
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

import * as base from "./roll-trail-r45-c.js";
import { drawRollTrail } from "./_roll_trail_r45.js";

// the parry variant of Rimefang's roll trail: the same drawing in the owner's GOLD ramp (gold = parry only).
export const meta = { ...base.meta, name: base.meta.name + " gold", options: { ...base.meta.options, palette: ["#2e1e00", "#5e4000", "#8c6400", "#c89200", "#ffc934", "#ffd650", "#fff08a", "#fffbd0"] } };

export function draw(p, t, o) {
  drawRollTrail(p, t, o, meta.duration);
}

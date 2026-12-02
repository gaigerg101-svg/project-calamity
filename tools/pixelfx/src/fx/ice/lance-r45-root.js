import * as base from "./lance-r45-a.js";
import { drawLance } from "./_lance_r45.js";

// Run 45 lane B: the Rot Serpent's ROOT LANCE = candidate A of Rimefang's lance in wood: the same long thin spear and crimson-hot point, a bark ramp, a few more embers.
export const meta = {
  ...base.meta,
  name: "Lance r45 root",
  desc: "A long thin root lance, bark-brown, the point burning crimson to white, a short wake and embers.",
  options: { ...base.meta.options, palette: ["#14090a", "#3b221f", "#5a3320", "#6b4230", "#8a5a38", "#9c6a42", "#c08a58", "#e0b080"], embers: 7, seed: 31 },
};

export function draw(p, t, o) {
  drawLance(p, t, o, meta.duration);
}

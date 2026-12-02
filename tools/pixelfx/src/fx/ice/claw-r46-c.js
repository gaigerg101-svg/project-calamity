import { drawClaw } from "./_claw_r46.js";

export const meta = {
  name: "Claw r46 C",
  desc: "Rimefang's claw smear on the rake1 swing (cell 256x176 = the body cell, origin = its feet anchor): c = three streaks + flung chips + a floor flash, danger ramp.",
  tags: ["ice", "claw", "smear", "melee", "directional", "one-shot", "calamity"],
  size: [256, 176],
  origin: [128, 146],
  duration: 0.3,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#5a1e2e", "#8c3a57", "#9a1d3c", "#e0314a", "#ff3b2f", "#ff7a66", "#f8f2e0"], mode: "c", chips: 14, seed: 5 },
};

export function draw(p, t, o) {
  drawClaw(p, t, o, meta.duration);
}

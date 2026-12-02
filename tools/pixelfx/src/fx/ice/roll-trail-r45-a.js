import { drawRollTrail } from "./_roll_trail_r45.js";

export const meta = {
  name: "Roll trail r45 A",
  desc: "Snow and ice dust kicked up behind a rolling boss, a short crimson speed smear.",
  tags: ["ice", "roll", "trail", "ground", "directional", "loop", "calamity"],
  size: [180, 130],
  origin: [130, 56],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2a0d1a", "#5a1e2e", "#9a1d3c", "#e0314a", "#ff5a6a", "#ff7a66", "#ffd0b0", "#fff0e8"], mode: "snow", radius: 42, chips: 30, puffs: 9, seed: 7 },
};

export function draw(p, t, o) {
  drawRollTrail(p, t, o, meta.duration);
}

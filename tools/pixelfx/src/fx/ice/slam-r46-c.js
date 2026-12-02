import { drawSlam } from "./_slam_r46.js";

export const meta = {
  name: "Slam r46 C",
  desc: "Rimefang's slam shockwave, both ways along the floor from the impact (origin = the impact on the floor line): c.",
  tags: ["ice", "slam", "shockwave", "ground", "one-shot", "calamity"],
  size: [400, 80],
  origin: [200, 66],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#5a1e2e", "#8c3a57", "#9a1d3c", "#e0314a", "#ff3b2f", "#ff7a66", "#f8f2e0"],
             ice: ["#131833", "#2c3764", "#4a577f", "#767f9e", "#b5b4d0", "#d0c8ff"], mode: "c", reach: 180, chips: 22, seed: 9 },
};

export function draw(p, t, o) {
  drawSlam(p, t, o, meta.duration);
}

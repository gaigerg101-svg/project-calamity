import { drawRoll } from "./_roll_r46.js";

export const meta = {
  name: "Roll r46 A",
  desc: "Rimefang's roll trail (origin = the ball's centre, rolling right, floor at +radius): a.",
  tags: ["ice", "roll", "trail", "ground", "directional", "loop", "calamity"],
  size: [220, 140],
  origin: [140, 70],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#5a1e2e", "#8c3a57", "#9a1d3c", "#e0314a", "#ff3b2f", "#ff7a66", "#f8f2e0"],
             ice: ["#131833", "#2c3764", "#4a577f", "#767f9e", "#b5b4d0", "#d0c8ff"], mode: "a", radius: 50, seed: 7 },
};

export function draw(p, t, o) {
  drawRoll(p, t, o, meta.duration);
}

import { drawLance } from "./_lance_r46.js";

export const meta = {
  name: "Lance r46 B",
  desc: "Rimefang's ice lance (origin = the point, flying right): b.",
  tags: ["ice", "lance", "projectile", "directional", "loop", "calamity"],
  size: [96, 24],
  origin: [88, 12],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#5a1e2e", "#8c3a57", "#9a1d3c", "#e0314a", "#ff3b2f", "#ff7a66", "#f8f2e0"],
             ice: ["#131833", "#2c3764", "#4a577f", "#767f9e", "#b5b4d0", "#d0c8ff"], mode: "b", length: 46 },
};

export function draw(p, t, o) {
  drawLance(p, t, o, meta.duration);
}

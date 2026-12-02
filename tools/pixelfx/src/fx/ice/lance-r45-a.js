import { drawLance } from "./_lance_r45.js";

export const meta = {
  name: "Lance r45 A",
  desc: "A long thin ice spear, the point burning crimson to white, a short frost wake and embers.",
  tags: ["ice", "lance", "projectile", "directional", "loop", "calamity"],
  size: [136, 40],
  origin: [112, 20],
  duration: 0.5,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#dfe9f8"], length: 58, half: 3.3, taper: 22, hotLen: 9, cone: false, wake: 34, puffs: 6, embers: 5, seed: 13 },
};

export function draw(p, t, o) {
  drawLance(p, t, o, meta.duration);
}

import { drawLance } from "./_lance_r45.js";

export const meta = {
  name: "Lance r45 B",
  desc: "A heavy short ice shard, broad in the body, the point burning crimson to white.",
  tags: ["ice", "lance", "projectile", "directional", "loop", "calamity"],
  size: [136, 40],
  origin: [112, 20],
  duration: 0.5,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#dfe9f8"], length: 30, half: 4.2, taper: 12, hotLen: 8, cone: false, wake: 18, puffs: 5, embers: 6, seed: 21 },
};

export function draw(p, t, o) {
  drawLance(p, t, o, meta.duration);
}

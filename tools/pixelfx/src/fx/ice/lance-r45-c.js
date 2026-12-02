import { drawLance } from "./_lance_r45.js";

export const meta = {
  name: "Lance r45 C",
  desc: "A tapering icicle spear, thick at the back, a hot crimson point and falling embers.",
  tags: ["ice", "lance", "projectile", "directional", "loop", "calamity"],
  size: [136, 40],
  origin: [112, 20],
  duration: 0.5,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#dfe9f8"], length: 38, half: 4.6, taper: 14, hotLen: 6, cone: true, wake: 22, puffs: 4, embers: 8, seed: 5 },
};

export function draw(p, t, o) {
  drawLance(p, t, o, meta.duration);
}

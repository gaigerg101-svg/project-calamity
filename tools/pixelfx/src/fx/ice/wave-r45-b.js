import { drawWave } from "./_wave_r45.js";

export const meta = {
  name: "Wave r45 B",
  desc: "A breaker of snow and ice running along the floor: a steep front, ice blades on its lip, chips thrown up, a crimson danger line ahead of it.",
  tags: ["ice", "wave", "ground", "projectile", "directional", "loop", "calamity"],
  size: [136, 64],
  origin: [112, 54],
  duration: 0.6,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#e4eefc"], mode: "breaker", height: 34, width: 64, chips: 9, puffs: 6, seed: 4 },
};

export function draw(p, t, o) {
  drawWave(p, t, o, meta.duration);
}

import { drawWave } from "./_wave_r45.js";

export const meta = {
  name: "Wave r45 C",
  desc: "A row of ice blades rising one after another behind a crimson-cracked front.",
  tags: ["ice", "wave", "ground", "projectile", "directional", "loop", "calamity"],
  size: [136, 64],
  origin: [112, 54],
  duration: 0.6,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#e4eefc"], mode: "blades", height: 40, width: 70, chips: 8, puffs: 5, seed: 9 },
};

export function draw(p, t, o) {
  drawWave(p, t, o, meta.duration);
}

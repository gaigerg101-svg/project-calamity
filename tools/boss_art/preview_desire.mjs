// node tools/boss_art/preview_desire.mjs out.png '[{...pose}, ...]' [scale]   : renders poses of desire_rig.mjs side by side (x3) for a look
import { writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { resolve } from "node:path";
const ROOT = resolve(import.meta.dirname, "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const R = await import("./desire_rig.mjs");
R.setScale(Number(process.argv[4] ?? 1.65));
const poses = JSON.parse(process.argv[3] ?? "[{}]");
const k = 4, CW = 120, CH = 120, AX = 60, AY = 106, n = poses.length, W = CW * n * k, H = CH * k;
const out = new Uint8ClampedArray(W * H * 4);
for (let i = 0; i < W * H; i++) out.set([40, 36, 60, 255], i * 4);
poses.forEach((pose, q) => {
  const r = R.posed(pose);
  for (let i = 0; i < r.n; i++) {
    const c = r.color[i], x = AX + r.xs[i] + (pose.x ?? 0), y = AY + r.ys[i] + (pose.y ?? 0);
    if (x < 0 || y < 0 || x >= CW || y >= CH) continue;
    for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) out.set([c & 255, (c >>> 8) & 255, (c >>> 16) & 255, 255], ((y * k + b) * W + (q * CW + x) * k + a) * 4);
  }
  // the ground line
  for (let x = 0; x < CW * k; x++) out.set([66, 56, 90, 255], (((AY + 1) * k) * W + q * CW * k + x) * 4);
});
writeFileSync(process.argv[2], encodePNG(W, H, out));
console.log("wrote", process.argv[2], "poses", n);

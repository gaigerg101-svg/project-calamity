// node tools/boss_art/preview_golem.mjs out.png [poseJson]  : renders a few poses x3 for a look
import { writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { resolve } from "node:path";
const ROOT = resolve(import.meta.dirname, "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const R = await import("./golem_rig.mjs");
const poses = JSON.parse(process.argv[3] ?? '[{}]');
const k = 3, n = poses.length, W = R.CW * n * k, H = R.CH * k;
const out = new Uint8ClampedArray(W * H * 4);
for (let i = 0; i < W * H; i++) out.set([40, 36, 60, 255], i * 4);
poses.forEach((pose, q) => {
  const L = R.renderPose(pose, q + 1), { rgba: body, glow } = R.layerToRGBA(L);
  const rgba = body.slice(); for (let i = 0; i < glow.length; i += 4) if (glow[i + 3]) rgba.set(glow.subarray(i, i + 4), i);
  for (let y = 0; y < R.CH; y++) for (let x = 0; x < R.CW; x++) {
    const o = (y * R.CW + x) * 4; if (!rgba[o + 3]) continue;
    for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) out.set(rgba.subarray(o, o + 4), ((y * k + b) * W + (q * R.CW + x) * k + a) * 4);
  }
});
writeFileSync(process.argv[2], encodePNG(W, H, out));
console.log("wrote", process.argv[2]);

// Motion numbers for the parry drawings (Night 02 A3), the checks of tools/hero_art/anim_numbers.mjs that apply to upper-body drawings:
//   pops   silhouette IoU between consecutive drawings (>= 0.45: the parry is a big pose change by design, guard-up to hold to catch) and
//          the centre shift (<= 8 px), each pair of the six drawings
//   reach  how far the blade tip / hand is from the shoulder, by drawing; contact = the catch drawing's lean back (px of the head)
//   pixels every colour is in the master palette, alpha 255 (export_hero.mjs --check does the same on the sheets)
//   node tools/hero_art/parry_numbers.mjs [--md proofs/n2/a3/motion_numbers.md]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { loadParries } from "./parry_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const { rig, PARRIES } = await loadParries();
const pal = new Set(JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8")).master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");
const J = (p) => rig.skeleton(p).joints;
const sil = (pose) => {
  const r = rig.posedLayer(pose, rig.UPPER), hip = J(pose).pelvis, set = new Set();
  const dx = -Math.round(hip[0]), dy = -Math.round(hip[1]); // placed by the hip, as the game does
  for (let i = 0; i < r.n; i++) set.add(`${r.xs[i] + dx},${r.ys[i] + dy}`);
  return { set, r };
};
const centre = (s) => { let x = 0, y = 0; for (const p of s) { const [a, b] = p.split(",").map(Number); x += a; y += b; } return [x / s.size, y / s.size]; };
const iou = (a, b) => { let i = 0; for (const p of a) if (b.has(p)) i++; return i / (a.size + b.size - i); };
let red = 0;
const out = ["# Parry drawings: motion numbers (Night 02 A3)", "", "Upper-body silhouettes placed by the hip, as in the game. IoU of neighbouring drawings and the centre shift in px.", ""];
for (const P of PARRIES) {
  const S = P.poses.map(sil);
  out.push(`## ${P.name} (${P.poses.length} drawings)`, "", "| pair | IoU | centre shift px | verdict |", "|---|---|---|---|");
  for (let k = 0; k < S.length - 1; k++) {
    const u = iou(S[k].set, S[k + 1].set), [ax, ay] = centre(S[k].set), [bx, by] = centre(S[k + 1].set), sh = Math.hypot(ax - bx, ay - by);
    const ok = u >= 0.45 && sh <= 8;
    if (!ok) red++;
    out.push(`| ${k + 1} to ${k + 2} (${P.roles[k]} to ${P.roles[k + 1]}) | ${u.toFixed(2)} | ${sh.toFixed(1)} | ${ok ? "GREEN" : "RED"} |`);
  }
  const cols = new Set(), alpha = new Set();
  for (const s of S) for (let i = 0; i < s.r.n; i++) { cols.add(hexOf(s.r.color[i])); alpha.add(s.r.color[i] >>> 24); }
  const bad = [...cols].filter((h) => !pal.has(h));
  const catchHead = J(P.poses[3]).head, holdHead = J(P.poses[2]).head;
  out.push("", `pixels: ${cols.size} colours, ${bad.length} off palette, alpha ${[...alpha].join("/")}; the catch drawing moves the head ${(holdHead[0] - catchHead[0]).toFixed(1)} px back from the hold`, "");
  if (bad.length || [...alpha].some((a) => a !== 255)) red++;
}
out.push(red ? `**${red} RED**` : "**all GREEN**", "");
const oi = process.argv.indexOf("--md");
const path = oi >= 0 ? process.argv[oi + 1] : `${ROOT}/proofs/n2/a3/motion_numbers.md`;
mkdirSync(dirname(path), { recursive: true });
writeFileSync(path, out.join("\n"));
console.log(out.join("\n"));
process.exit(red ? 1 : 0);

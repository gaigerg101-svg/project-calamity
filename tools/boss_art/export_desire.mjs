// Exports Desire as game sheets (Night 02, lane B, block B3). Same exporter shape as tools/boss_art/export_golem.mjs.
//   node tools/boss_art/export_desire.mjs            -> assets/approved/bosses/desire/{desire,desire_glow}.png + .json
//   node tools/boss_art/export_desire.mjs --check    -> numbers only (palette, alpha, attack frames vs the pose tables), writes nothing
//   node tools/boss_art/export_desire.mjs --preview  -> also proofs/n2/b4/desire_<move>.png contact strips (x4)
// Input: data/anim/boss_desire_<move>.json (pose tables, see tools/boss_art/make_desire_tables.py) and data/bosses/desire.json
// (attack frame data: each attack's startup + active + recovery must equal its pose table's timeline).
// Output: desire.png = the body (drawn by tools/boss_art/desire_rig.mjs, the pixelfx fighter rig dressed as Desire), desire_glow.png =
// only the emissive pixels (halo, eyes, veins), drawn above the body in the game with a colour above 1.0 so the 2D glow lifts them.
// Pose keys the rig does not know: y (hover, px, negative is up), x (sideways, px), fade (0..1: a 4x4 ordered dither removes that share of
// the pixels: the blink). Alpha is 0 or 255 everywhere.
import { readFileSync, writeFileSync, mkdirSync, readdirSync, existsSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import * as R from "./desire_rig.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const { encodePNG } = await import(pathToFileURL(`${ROOT}/tools/pixelfx/tools/lib/png.mjs`).href);
const CHECK = process.argv.includes("--check"), PREVIEW = process.argv.includes("--preview");
const OUT_DIR = `${ROOT}/assets/approved/bosses/desire`, PROOF = `${ROOT}/proofs/n2/b4`;
const SCALE = 1.65, CW = 128, CH = 112, AX = 64, AY = 102;
R.setScale(SCALE);
const PART = { halo: 27, eye: 28, vein: 29 };
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);

const files = readdirSync(`${ROOT}/data/anim`).filter((f) => /^boss_desire_.*\.json$/.test(f)).sort();
const ORDER = ["idle", "talk", "drift", "vanish", "appear", "tele", "fan", "pillars", "stop_in", "stop_hold", "stop_out", "hurt", "withdraw", "catch"];
const tables = Object.fromEntries(files.map((f) => { const d = JSON.parse(readFileSync(`${ROOT}/data/anim/${f}`, "utf8")); return [d.move, d]; }));
const moves = [...ORDER.filter((m) => tables[m]), ...Object.keys(tables).filter((m) => !ORDER.includes(m))];
const boss = existsSync(`${ROOT}/data/bosses/desire.json`) ? JSON.parse(readFileSync(`${ROOT}/data/bosses/desire.json`, "utf8")) : null;

const drawings = [], anims = {}, problems = [];
for (const move of moves) {
  const t = tables[move], index = {}, t2f = [];
  for (const [pname, hold] of t.timeline) {
    if (!(pname in index)) { index[pname] = drawings.length; drawings.push({ name: `${move}_${pname}`, move, pname, pose: t.poses[pname] }); }
    for (let i = 0; i < hold; i++) t2f.push(index[pname]);
  }
  anims[move] = { first: Math.min(...Object.values(index)), count: Object.keys(index).length, tick_to_frame: t2f, loop: !!t.loop, ticks: t2f.length, source: t.source };
  if (t.attack && boss) {
    const a = boss.attacks[t.attack];
    if (!a) problems.push(`${move}: data/bosses/desire.json has no attack '${t.attack}'`);
    else if (a.startup_f + a.active_f + a.recovery_f !== t2f.length) problems.push(`${move}: attack frames ${a.startup_f}+${a.active_f}+${a.recovery_f} = ${a.startup_f + a.active_f + a.recovery_f} but the pose table is ${t2f.length} ticks`);
  }
}

// ---- render every drawing into one cell: { body: Uint32Array(CW*CH), glow: Uint32Array(CW*CH), sockets }
const pal = JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8"));
const allowed = new Set(pal.master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");
const rendered = drawings.map((d) => {
  const pose = d.pose, r = R.posed(pose), ox = AX + Math.round(pose.x ?? 0), oy = AY + Math.round(pose.y ?? 0), fade = pose.fade ?? 0;
  const body = new Uint32Array(CW * CH), glow = new Uint32Array(CW * CH), glowAt = new Map();
  for (let i = 0; i < r.n; i++) {
    const x = ox + r.xs[i], y = oy + r.ys[i];
    if (x < 0 || y < 0 || x >= CW || y >= CH) { problems.push(`${d.name}: pixel outside the cell at ${x},${y}`); continue; }
    if (fade > 0 && BAYER[(y & 3) * 4 + (x & 3)] < fade) continue;
    const c = (0xff000000 | r.color[i]) >>> 0;
    body[y * CW + x] = c;
    if (r.part[i] === PART.halo || r.part[i] === PART.eye || r.part[i] === PART.vein) glowAt.set(y * CW + x, c);
  }
  for (const [idx, c] of glowAt) if (body[idx] === c) glow[idx] = c;  // an outline pixel written later wins: it is not emissive
  const sk = R.skeleton(pose).joints, J = (n) => [Math.round(ox + sk[n][0]), Math.round(oy + sk[n][1])];
  const head = J("head"), sockets = {
    feet: [ox, oy], hand_r: J("handN"), hand_l: J("handF"), head, chest: J("chest"), pelvis: J("pelvis"),
    halo: [head[0] - Math.round(0.8 * SCALE), head[1] - Math.round(1.2 * SCALE + 2.2)],
    palm: [J("handN")[0], J("handN")[1] - 2],
  };
  return { d, body, glow, sockets, n: r.n };
});

const report = { drawings: drawings.length, ticks: Object.fromEntries(moves.map((m) => [m, anims[m].ticks])), off_palette: [], problems };
{
  const cols = new Set();
  for (const r of rendered) for (const L of [r.body, r.glow]) for (let i = 0; i < L.length; i++) if (L[i]) cols.add(hexOf(L[i]));
  report.colours = cols.size;
  report.off_palette = [...cols].filter((h) => !allowed.has(h));
  const stand = rendered.find((r) => r.d.name === "idle_a");
  let top = 1e9, bottom = -1;
  for (let i = 0; i < stand.body.length; i++) if (stand.body[i] && !stand.glow[i]) { top = Math.min(top, Math.floor(i / CW)); bottom = Math.max(bottom, Math.floor(i / CW)); }
  report.standing_height_px = bottom - top + 1;  // body only (the halo is above it); the hover is inside this span
  report.empty_drawings = rendered.filter((r) => r.n > 0 && !r.body.some((v) => v)).map((r) => r.d.name);
}
if (report.off_palette.length || report.problems.length) {
  console.error(JSON.stringify(report));
  console.error("export_desire: checks failed");
  process.exit(1);
}
console.log(JSON.stringify(report));
// ---- motion numbers (vision cannot judge motion, numbers can): per move, how far the body's centre of mass and each hand travel between
// consecutive drawings, whether the first and last drawing of a loop match (a loop must close), the silhouette overlap between neighbours
// and how many ticks each drawing is held. Written to proofs/n2/b3/desire_motion.txt (and printed with --numbers).
{
  const centre = (r) => { let sx = 0, sy = 0, n = 0; for (let i = 0; i < r.body.length; i++) if (r.body[i] && !r.glow[i]) { sx += i % CW; sy += Math.floor(i / CW); n++; } return n ? [sx / n, sy / n, n] : null; };
  const iou = (a, b) => { let u = 0, k = 0; for (let i = 0; i < a.body.length; i++) { const x = !!a.body[i], y = !!b.body[i]; if (x || y) u++; if (x && y) k++; } return u ? k / u : 1; };
  const rows = [["move", "drawings", "ticks", "max body shift px", "max hand shift px", "min overlap", "loop closes", "longest hold"]];
  for (const m of moves) {
    const idx = []; for (let i = 0; i < drawings.length; i++) if (drawings[i].move === m) idx.push(i);
    let bs = 0, hs = 0, mo = 1;
    for (let i = 1; i < idx.length; i++) {
      const a = rendered[idx[i - 1]], b = rendered[idx[i]], ca = centre(a), cb = centre(b);
      if (ca && cb) bs = Math.max(bs, Math.hypot(ca[0] - cb[0], ca[1] - cb[1]));
      hs = Math.max(hs, Math.hypot(a.sockets.hand_r[0] - b.sockets.hand_r[0], a.sockets.hand_r[1] - b.sockets.hand_r[1]), Math.hypot(a.sockets.hand_l[0] - b.sockets.hand_l[0], a.sockets.hand_l[1] - b.sockets.hand_l[1]));
      if (ca && cb) mo = Math.min(mo, iou(a, b));
    }
    let closes = "n/a";
    if (anims[m].loop && idx.length > 1) { const a = rendered[idx[idx.length - 1]], b = rendered[idx[0]], ca = centre(a), cb = centre(b); closes = ca && cb ? (Math.hypot(ca[0] - cb[0], ca[1] - cb[1]) <= 3 ? "yes" : "NO") : "n/a"; }
    const holds = tables[m].timeline.map((t) => t[1]);
    rows.push([m, idx.length, anims[m].ticks, bs.toFixed(1), hs.toFixed(1), mo.toFixed(2), closes, Math.max(...holds)]);
  }
  const text = rows.map((r) => r.join("\t")).join("\n") + "\n";
  if (process.argv.includes("--numbers")) console.log(text);
  if (!CHECK || process.argv.includes("--numbers")) { mkdirSync(PROOF, { recursive: true }); writeFileSync(`${PROOF}/desire_motion.txt`, text); }
}
if (CHECK) process.exit(0);

// ---- pack: one cell for every drawing, 20 columns
const n = rendered.length, cols = Math.floor(2560 / CW), rows = Math.ceil(n / cols), W = cols * CW, H = rows * CH;
function pack(pick) {
  const rgba = new Uint8ClampedArray(W * H * 4);
  rendered.forEach((r, i) => {
    const buf = pick(r), ox = (i % cols) * CW, oy = Math.floor(i / cols) * CH;
    for (let y = 0; y < CH; y++) for (let x = 0; x < CW; x++) {
      const c = buf[y * CW + x]; if (!c) continue;
      const o = ((oy + y) * W + ox + x) * 4;
      rgba[o] = c & 255; rgba[o + 1] = (c >>> 8) & 255; rgba[o + 2] = (c >>> 16) & 255; rgba[o + 3] = 255;
    }
  });
  return rgba;
}
const body = pack((r) => r.body), glow = pack((r) => r.glow);
const meta = {
  schema: "boss-1", boss: "desire", source: "tools/boss_art/export_desire.mjs (desire_rig.mjs, data/anim/boss_desire_*.json)",
  cell: [CW, CH], anchor: [AX, AY], atlas_cols: cols, sheet: [W, H], glow_sheets: ["desire_glow.png"], standing_height_px: report.standing_height_px,
  frame_names: drawings.map((d) => d.name),
  frames: drawings.map((d, i) => ({ filename: d.name, frame: { x: (i % cols) * CW, y: Math.floor(i / cols) * CH, w: CW, h: CH } })),
  // tools/pixel_lint.py reads the animations that have from/to (feet baseline, flicker): hovering and fading moves are not feet strips, so only the
  // one-drawing `catch` is listed (a sheet with no such animation would be linted as one long strip).
  animations: Object.fromEntries(Object.entries(anims).map(([k, a]) => [k, k === "catch" ? { ...a, from: a.first, to: a.first + a.count - 1 } : a])),
  sockets: Object.fromEntries(rendered.map((r) => [r.d.name, r.sockets])),
};
mkdirSync(OUT_DIR, { recursive: true });
const save = (name, w, h, data) => writeFileSync(`${OUT_DIR}/${name}`, encodePNG(w, h, data));
save("desire.png", W, H, body);
save("desire_glow.png", W, H, glow);
writeFileSync(`${OUT_DIR}/desire.json`, JSON.stringify(meta, null, 1));
writeFileSync(`${OUT_DIR}/desire_glow.json`, JSON.stringify({ frames: meta.frames, animations: { glow: [] }, note: "emissive pixels only (halo, eyes, veins), same layout as desire.png" }, null, 1));
console.log("wrote", OUT_DIR);

// ---- previews: each move as a strip of its drawings (x3) over a dark ground, plus all of them
if (PREVIEW) {
  mkdirSync(PROOF, { recursive: true });
  const k = 3, bg = [40, 36, 60];
  const strip = (list, name, maxPerRow = 10) => {
    const per = Math.min(list.length, maxPerRow), rr = Math.ceil(list.length / per), w = per * CW * k, h = rr * CH * k, out = new Uint8ClampedArray(w * h * 4);
    for (let i = 0; i < w * h; i++) out.set([...bg, 255], i * 4);
    list.forEach((idx, q) => {
      const cx = (idx % cols) * CW, cy = Math.floor(idx / cols) * CH, gx = (q % per) * CW * k, gy = Math.floor(q / per) * CH * k;
      for (let y = 0; y < CH; y++) for (let x = 0; x < CW; x++) {
        const o = ((cy + y) * W + cx + x) * 4; if (!body[o + 3]) continue;
        for (let b = 0; b < k; b++) for (let a = 0; a < k; a++) out.set(body.subarray(o, o + 4), ((gy + y * k + b) * w + gx + x * k + a) * 4);
      }
      for (let x = 0; x < CW * k; x++) out.set([66, 56, 90, 255], ((gy + (AY + 1) * k) * w + gx + x) * 4);
    });
    writeFileSync(`${PROOF}/${name}.png`, encodePNG(w, h, out));
  };
  const all = [];
  for (const m of moves) {
    const idx = []; for (let i = 0; i < drawings.length; i++) if (drawings[i].move === m) idx.push(i);
    strip(idx, `desire_${m}`, 8);
    all.push(...idx);
  }
  console.log("wrote previews to", PROOF);
}

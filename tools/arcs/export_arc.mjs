#!/usr/bin/env node
// CALAMITY RUN 05 LANE B: copy of tools/pixelfx/tools/game-export.mjs plus --center cx,cy (local coords of the swing centre):
// the painter then rotates the effect about that point and the sheet pivot sits on it, so every angle row keeps the pivot at the same
// cell position (melee/* effects have their origin at the FEET; the blade swings round a point 26 px above it).
// CALAMITY ADDITION (not part of upstream pixelfx). Exports one effect as a GAME-READY sprite sheet:
//   * native pixels at scale 1, never resampled
//   * alpha is 0 or 255 only (translucency is turned into the library's own 4x4 Bayer dither)
//   * glow is NOT baked in (light = 0); the game's HDR 2D glow lights the bright pixels at runtime
//   * optional pre-rendered angle variants (pixelfx `angle` rotation, or the effect's own `aim` option)
//   * optional palette snap to art/palette.json (nearest colour from a named subset; never k-means)
//   * cropped to the union of every frame and angle, pivot kept inside, cell sizes forced even
// Output: <out>/<name>.png (rows = angles, columns = frames) and <out>/<name>.json (Aseprite-style frames,
// one frameTag per angle "a000", "a045"..., plus meta.pixelfx with fps, pivot, angles and act timing).
//
//   node tools/game-export.mjs calamity/ferrum-slash --name ferrum_slash_arc --out ../../assets/wip/fx/ferrum_slash_arc \
//        --opts '{"palette":["#4e1030","#9a1d3c","#e0314a","#ff7a66","#f8f2e0"]}' --angles 0,45,-45 \
//        --snap ferrum,white --ramp ferrum --max 96
//
// Flags: --name N  --out DIR  --opts JSON  --angles a,b,c (degrees, clockwise on screen, default 0)
//   --angle-opt angle|aim (default angle: painter rotation about the effect origin; aim: pass radians as `aim`)
//   --fps N (must divide 60)  --seed N  --pivot dx,dy (offset from the effect origin)  --pad N (default 1)
//   --snap names (ramps or master colour names from art/palette.json)  --palette FILE  --max N (largest allowed cell side)
//   --keep-tail (do not trim trailing empty frames)  --tail-min N (also drop trailing frames with fewer than N opaque pixels)
//   --ramp NAME (metadata only)

import { join, resolve, dirname } from "node:path";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { ROOT, loadEffect, renderFrames, save, canvas } from "../pixelfx/tools/lib/fxlib.mjs";
import { actTiming } from "../pixelfx/src/core/index.js";

const args = process.argv.slice(2), flags = {}, ids = [];
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (!a.startsWith("--")) ids.push(a);
  else if (["keep-tail"].includes(a.slice(2))) flags[a.slice(2)] = true;
  else flags[a.slice(2)] = args[++i];
}
if (ids.length !== 1 || !flags.out) {
  console.error("usage: node tools/game-export.mjs <effect id> --out DIR [--name N] [--opts JSON] [--angles 0,45] [--snap ferrum,white] [--max N]");
  process.exit(1);
}

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
const hexRgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const here = dirname(fileURLToPath(import.meta.url));
const paletteFile = flags.palette ? resolve(flags.palette) : resolve(here, "..", "..", "art", "palette.json");

function snapSet(spec) {
  if (!spec) return null;
  const pal = JSON.parse(readFileSync(paletteFile, "utf8")), out = [];
  for (const name of spec.split(",").map((s) => s.trim()).filter(Boolean)) {
    if (pal.ramps[name]) out.push(...pal.ramps[name]);
    else {
      const m = pal.master.find((c) => c.name === name);
      if (!m) throw new Error(`--snap: "${name}" is neither a ramp nor a master colour in ${paletteFile}`);
      out.push(m.hex);
    }
  }
  return [...new Set(out.map((h) => h.toLowerCase()))].map((h) => ({ hex: h, rgb: hexRgb(h) }));
}
// perceptual-ish weighted distance, cheap and stable
const dist = (a, b) => {
  const rm = (a[0] + b[0]) / 2, dr = a[0] - b[0], dg = a[1] - b[1], db = a[2] - b[2];
  return (2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db;
};

/** RGBA frame (w*h*4) -> alpha 0/255 only, optionally snapped. Returns a new Uint8ClampedArray. */
function clean(rgba, w, h, snap) {
  const out = new Uint8ClampedArray(rgba.length), cache = new Map();
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4, a = rgba[i + 3];
      if (a === 0) continue;
      if (a < 255 && a / 255 <= BAYER[((y & 3) << 2) | (x & 3)]) continue; // ordered dither: translucency -> 0/255
      let r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      if (snap) {
        const key = (r << 16) | (g << 8) | b;
        let c = cache.get(key);
        if (!c) {
          let best = Infinity;
          for (const s of snap) { const d = dist([r, g, b], s.rgb); if (d < best) { best = d; c = s.rgb; } }
          cache.set(key, c);
        }
        [r, g, b] = c;
      }
      out[i] = r; out[i + 1] = g; out[i + 2] = b; out[i + 3] = 255;
    }
  return out;
}

const id = ids[0], name = flags.name ?? id.split("/")[1].replace(/-/g, "_");
let fx = await loadEffect(id);
if (flags.center) {
  // re-centre: local point (cx, cy) becomes the origin the painter rotates about and the pivot of the sheet
  const [cx, cy] = flags.center.split(",").map(Number), mod = fx.mod;
  const shift = (p, f) => {
    const tx = p.tx, ty = p.ty;
    p.tx = tx - (cx * p.fx * p.cs - cy * p.sn);
    p.ty = ty - (cx * p.fx * p.sn + cy * p.cs);
    try { return f(); } finally { p.tx = tx; p.ty = ty; }
  };
  const wrapped = { ...mod, meta: { ...mod.meta, origin: [mod.meta.origin[0] + cx, mod.meta.origin[1] + cy] } };
  if (mod.create) {
    wrapped.create = (o) => {
      const inst = mod.create(o), w = Object.create(inst);
      if (inst.draw) w.draw = (p, layer) => shift(p, () => inst.draw(p, layer));
      if (inst.drawBack) w.drawBack = (p, layer) => shift(p, () => inst.drawBack(p, layer));
      return w;
    };
  } else {
    wrapped.draw = (p, t, o) => shift(p, () => mod.draw(p, t, o));
    if (mod.drawBack) wrapped.drawBack = (p, t, o) => shift(p, () => mod.drawBack(p, t, o));
  }
  fx = { ...fx, mod: wrapped, meta: wrapped.meta };
}
const angles = (flags.angles ?? "0").split(",").map((s) => +s.trim());
const angleOpt = flags["angle-opt"] ?? "angle";
const userOpts = flags.opts ? JSON.parse(flags.opts) : {};
const fps = flags.fps ? +flags.fps : fx.meta.fps;
// --speed S: play the effect S times faster than it was authored (rendered at fps/S (each frame covers S/fps s of effect time), played at fps); --skip T: drop the first T seconds of effect time
const speed = flags.speed ? +flags.speed : 1, skipT = flags.skip ? +flags.skip : 0, skipN = Math.round((skipT * fps) / speed);
if (60 % fps !== 0) throw new Error(`fps ${fps} does not divide 60: frames would not land on whole physics ticks (use --fps 30, 20, 15 or 12)`);
const snap = snapSet(flags.snap);
const [W, H] = fx.meta.size, margin = Math.max(W, H); // room for rotated variants; cropped away below

// 1. render every angle with the library's own renderer: no actor, no glow, transparent background
const perAngle = [];
for (const deg of angles) {
  const rad = ((deg + (flags["angle-offset"] ? +flags["angle-offset"] : 0)) * Math.PI) / 180; // --angle-offset: the effect's own direction (uppercut points up: 90); tags keep the blow direction
  const options = { ...userOpts, light: 0, [angleOpt]: angleOpt === "angle" || angleOpt === "aim" ? rad : deg };
  const r0 = renderFrames(fx, { fps: fps / speed, seed: flags.seed ? +flags.seed : undefined, bg: "none", actor: false, margin, options });
  const r = { ...r0, frames: r0.frames.slice(skipN), n: r0.frames.length - skipN };
  const cropped = r.frames.map((f) => clean(f.clear, r.w, r.h, snap));
  if (flags.crop) {
    // --crop l,t,r,b (Run 06 lane B): keep only pixels within l px left, t up, r right, b down of the effect origin (after the rotation); the rest is dropped
    const [cl, ct, cr, cb] = flags.crop.split(",").map(Number), ox = fx.meta.origin[0] + margin, oy = fx.meta.origin[1] + margin;
    for (const px of cropped)
      for (let y = 0; y < r.h; y++)
        for (let x = 0; x < r.w; x++)
          if (x < ox - cl || x > ox + cr || y < oy - ct || y > oy + cb) px[(y * r.w + x) * 4 + 3] = 0;
  }
  perAngle.push({ deg, r, frames: cropped });
}
const { w: FW, h: FH, n: N0 } = perAngle[0].r;

// 1b. --drop a-b[,c-d] (Run 06 lane B): remove those frame indexes (after --skip), e.g. the stock caster's white silhouette; --last N keeps frames 0..N only
if (flags.drop || flags.last) {
  const gone = new Set();
  for (const part of (flags.drop ?? "").split(",").filter(Boolean)) { const [a, b] = part.split("-").map(Number); for (let i = a; i <= (b ?? a); i++) gone.add(i); }
  for (const a of perAngle) {
    const keep = a.frames.map((_, i) => i).filter((i) => !gone.has(i) && (!flags.last || i <= +flags.last));
    a.frames = keep.map((i) => a.frames[i]);
  }
}
// 2. trim trailing frames that are empty at every angle
let N = perAngle[0].frames.length;
if (!flags["keep-tail"]) {
  const tailMin = flags["tail-min"] ? +flags["tail-min"] : 1; // trailing frames with fewer opaque pixels than this (at every angle) are dropped
  const few = (px) => { let n = 0; for (let i = 3; i < px.length; i += 4) if (px[i] && ++n >= tailMin) return false; return true; };
  while (N > 1 && perAngle.every((a) => few(a.frames[N - 1]))) N--;
}

// 3. union bounding box over everything, plus the pivot, plus padding; cell sizes forced even
const [OX, OY] = fx.meta.origin;
const pv = flags.pivot ? flags.pivot.split(",").map(Number) : [0, 0];
const pivotFrame = [OX + margin + pv[0], OY + margin + pv[1]]; // frame coords include the margin shift
let x0 = pivotFrame[0], y0 = pivotFrame[1], x1 = pivotFrame[0], y1 = pivotFrame[1], any = false;
for (const a of perAngle)
  for (let f = 0; f < N; f++) {
    const px = a.frames[f];
    for (let y = 0; y < FH; y++)
      for (let x = 0; x < FW; x++)
        if (px[(y * FW + x) * 4 + 3]) { any = true; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
  }
if (!any) throw new Error(`${id}: rendered nothing`);
const pad = flags.pad !== undefined ? +flags.pad : 1;
x0 -= pad; y0 -= pad; x1 += pad; y1 += pad;
let CW = x1 - x0 + 1, CH = y1 - y0 + 1;
if (CW % 2) { CW++; x1++; }
if (CH % 2) { CH++; y1++; }
const pivot = [pivotFrame[0] - x0, pivotFrame[1] - y0];
if (flags.max && Math.max(CW, CH) > +flags.max) {
  console.error(`${id}: cell ${CW}x${CH} exceeds --max ${flags.max}. Reduce the effect's size options (radius, scale) or crop.`);
  process.exit(2);
}

// 4. lay out: rows = angles, columns = frames
// pixel_lint caps a sheet at 2560x2048: a single-angle sheet wraps into a grid (meta.pixelfx.columns), several angles keep one row per angle
const COLS = angles.length === 1 ? Math.max(1, Math.min(N, Math.floor(2560 / CW))) : N, PER = Math.ceil(N / COLS);
const img = canvas(COLS * CW, angles.length * PER * CH, [0, 0, 0, 0]);
const frames = [], tags = [];
perAngle.forEach((a, row) => {
  for (let f = 0; f < N; f++) {
    const src = a.frames[f], dx = (f % COLS) * CW, dy = (row * PER + Math.floor(f / COLS)) * CH;
    for (let y = 0; y < CH; y++)
      for (let x = 0; x < CW; x++) {
        const sx = x0 + x, sy = y0 + y;
        if (sx < 0 || sy < 0 || sx >= FW || sy >= FH) continue;
        const s = (sy * FW + sx) * 4;
        if (src[s + 3]) img.data.set([src[s], src[s + 1], src[s + 2], 255], ((dy + y) * COLS * CW + dx + x) * 4);
      }
    const tag = `a${String(((Math.round(a.deg) % 360) + 360) % 360).padStart(3, "0")}`;
    frames.push({
      filename: `${name} ${tag} ${f}`, frame: { x: dx, y: dy, w: CW, h: CH }, rotated: false, trimmed: false,
      spriteSourceSize: { x: 0, y: 0, w: CW, h: CH }, sourceSize: { w: CW, h: CH }, duration: Math.round(1000 / fps),
    });
  }
  tags.push({ name: `a${String(((Math.round(a.deg) % 360) + 360) % 360).padStart(3, "0")}`, from: row * N, to: row * N + N - 1, direction: "forward" });
});

// 5. act timing without the (large) pose data
const tim = actTiming(fx.mod);
// effect time -> playback time of this sheet
const pt = (t) => Math.round(((t - skipT) / speed) * 10000) / 10000;
let act = tim ? { windup: tim.windup / speed, recovery: tim.recovery / speed, hits: tim.hits.map((h) => ({ t: pt(h.t), freeze: h.freeze, shake: h.shake, amp: h.amp, push: h.push })) } : null;
if (!act && flags.hits) act = { windup: 0, recovery: 0, hits: flags.hits.split(",").map((t) => ({ t: pt(+t), freeze: flags.freeze ? +flags.freeze : 0.06 })) };
const json = {
  frames,
  meta: {
    app: "https://github.com/patch-gg/pixelfx + tools/game-export.mjs (Calamity)", version: "1", image: `${name}.png`, format: "RGBA8888",
    size: { w: COLS * CW, h: angles.length * PER * CH }, scale: "1", frameTags: tags,
    pixelfx: {
      id: fx.id, name: fx.meta.name, fps, loop: !!fx.meta.loop, frames: N, frameSize: [CW, CH], pivot, columns: COLS,
      angles: angles.map((d) => Math.round(d)), angleOption: angleOpt, ramp: flags.ramp ?? null, snap: flags.snap ?? null,
      options: userOpts, ...(act ? { act } : {}),
    },
  },
};
const out = resolve(flags.out);
save(join(out, `${name}.png`), img.png());
save(join(out, `${name}.json`), JSON.stringify(json, null, 1));
console.log(`${id} -> ${join(out, name + ".png")}  cell ${CW}x${CH}  ${N} frames x ${angles.length} angles @${fps}fps  pivot ${pivot}  ${act ? "act" : "no act"}`);

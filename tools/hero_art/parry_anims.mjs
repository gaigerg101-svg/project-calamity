// Night 02 A3: the parry drawings from the pose tables data/anim/hero_parry_<weapon>.json. Node only.
//   import { loadParries } from "./parry_anims.mjs";  const { rig, H, PARRIES } = await loadParries();
// Each PARRIES entry: { name ("parry_ferrum"), t2f ([0..5], one tick per drawing: MoveRunner lays the real timing over them), loop: false,
//   poses (rig poses), labels, roles, weapon, anim: "parry" }. Upper body only: the legs layer follows movement.
import { readFileSync, readdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
export const TABLE_DIR = `${ROOT}/data/anim`;
const FIELDS = ["lean", "fx", "fy", "bx", "by", "hy", "hx", "hair", "coat", "hairX", "coatX", "sa", "sb", "two", "twist", "turn", "nocked", "pull"];

export async function loadParries() {
  const PFX = `${ROOT}/tools/pixelfx`;
  const rig = await imp(`${PFX}/src/fx/calamity/hero_rig.js`);
  const H = await imp(`${PFX}/src/fx/calamity/hero_poses.js`);
  rig.setScale(H.SCALE);
  const PARRIES = [];
  for (const f of readdirSync(TABLE_DIR).filter((n) => /^hero_parry_.+\.json$/.test(n)).sort()) {
    const t = JSON.parse(readFileSync(`${TABLE_DIR}/${f}`, "utf8"));
    const poses = t.poses.map((p) => {
      const q = { ...H.IDLE, lean: 0 };
      for (const k of FIELDS) if (p[k] !== undefined) q[k] = p[k];
      if (t.weapon) q.weapon = t.weapon;
      if (t.offWeapon) q.offWeapon = t.offWeapon;
      if (p.ward) q.ward = true; // marks the drawings that carry the 'ward' socket (a few px ahead of the near hand)
      return q;
    });
    PARRIES.push({ name: t.anim, file: f, poses, t2f: poses.map((_, i) => i), loop: false, labels: t.poses.map((p) => p.label), roles: t.poses.map((p) => p.role), weapon: t.weapon });
  }
  return { rig, H, PARRIES };
}

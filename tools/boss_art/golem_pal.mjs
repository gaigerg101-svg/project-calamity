// Master-palette colours the Golem uses (art/palette.json master names in the comments), as pixelfx ABGR integers.
const abgr = (h) => (0xff000000 | (parseInt(h.slice(5, 7), 16) << 16) | (parseInt(h.slice(3, 5), 16) << 8) | parseInt(h.slice(1, 3), 16)) >>> 0;
// The skin: "new" (Run 03 B3, the scrapped academy golem: slate, charcoal, ivory edges, rust bands, gold cracks) or "old" (Night 02,
// the tan and pink Castoff; kept so the A/B switch has something to switch back to). Choose with GOLEM_SKIN=old|new or --skin old|new.
const argv = typeof process !== "undefined" ? process.argv : [];
const argSkin = argv.find((a) => a.startsWith("--skin="))?.slice(7) ?? (argv.includes("--skin") ? argv[argv.indexOf("--skin") + 1] : undefined);
export const SKIN = (argSkin ?? (typeof process !== "undefined" ? process.env.GOLEM_SKIN : undefined) ?? "new") === "old" ? "old" : "new";
export const HEX = {
  ink: "#0b0912", char: "#23202b", slate: "#4a4e5c", lav: "#766c98", ivory: "#d9cbb0", white: "#f8f2e0", bone: "#b8a58a",
  rust: "#7a2e3a", rust_hi: "#7a3f48", gold: "#f2a93b", hot: "#fff08a",
  // new skin extras, all master colours: night, leather_dark / leather_mid (the rust bands), umbra_2 (rust highlight), ichor_2 (dim ember), steel
  night: "#1a1526", lea_d: "#3b221f", lea_m: "#6b4230", umbra: "#bf5700", ichor2: "#e08a14", steel: "#b5b4d0", danger: "#ff3b2f",
};
export const SHELL = Object.fromEntries(Object.entries(HEX).map(([k, v]) => [k, abgr(v)]));
export const abgrHex = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");

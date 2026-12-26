// Loads the node's texts (SIM/web/ui) + the web app's wording swaps (Seismic-web/src/i18n/webTexts.ts).
const fs = require("fs"), vm = require("vm"), path = require("path");
const ROOT = path.resolve(__dirname, "../../..");
const UI = path.join(ROOT, "SIM/web/ui/");
function load() {
  const ctx = { window: { Seismic: { utils: {}, core: {} } }, document: { documentElement: {} } };
  vm.createContext(ctx);
  for (const f of ["assets/js/utils/glossary.js", "assets/js/utils/i18n.js", "assets/js/core/Mascot.js"])
    vm.runInContext(fs.readFileSync(UI + f, "utf8"), ctx);
  const S = ctx.window.Seismic, G = S.utils.Glossary, I = S.utils.I18n;
  I.apply = () => {};
  const src = fs.readFileSync(UI + "assets/js/utils/i18n.js", "utf8");
  const html = fs.readFileSync(UI + "index.html", "utf8");
  const enMarkup = {};
  for (const m of html.matchAll(/data-i18n="([\w.]+)"[^>]*>([^<]+)</g)) enMarkup[m[1]] = m[2].trim().replace(/&amp;/g, "&");
  const keys = new Set([...[...src.matchAll(/^\s+"([a-z][\w.]+)":/gm)].map((m) => m[1]), ...Object.keys(enMarkup)]);
  const DICT = { en: {}, ceb: {}, fil: {} };
  for (const k of keys) for (const l of ["en", "ceb", "fil"]) {
    I.set(l);
    const v = I.t(k);
    if (v !== k) DICT[l][k] = v;
  }
  for (const [k, v] of Object.entries(enMarkup)) if (!(k in DICT.en)) DICT.en[k] = v;
  const TERMS = JSON.parse(JSON.stringify(G.TERMS)), TR = JSON.parse(JSON.stringify(G.TR));
  const FELT = { en: G.felt("en"), ceb: G.felt("ceb"), fil: G.felt("fil") };
  // web wording (TS -> JS by dropping the type annotations)
  let w = fs.readFileSync(path.join(ROOT, "Seismic-web/src/i18n/webTexts.ts"), "utf8");
  w = w.replace(/export const (\w+)\s*:[^=]+=/g, "exports.$1 =");
  const web = {}; vm.runInNewContext(w, { exports: web });
  const msrc = fs.readFileSync(UI + "assets/js/core/Mascot.js", "utf8");
  return { TERMS, TR, FELT, ORDER: [...G.ORDER], DICT, web, msrc, ctx };
}
const swapAll = (obj, map) => {
  if (typeof obj === "string") return map.has(obj) ? map.get(obj) : obj;
  if (Array.isArray(obj)) return obj.map((v) => swapAll(v, map));
  if (obj && typeof obj === "object") return Object.fromEntries(Object.entries(obj).map(([k, v]) => [k, swapAll(v, map)]));
  return obj;
};
module.exports = { load, swapAll };

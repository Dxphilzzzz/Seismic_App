// Generates the mobile app's Help texts, translations and Bantay pictures from
// the node's dashboard (SIM/web/ui) and the web app's wording (Seismic-web).
//   node tools/gen_texts/gen.cjs
// Writes assets/i18n/texts.json and assets/bantay/<pose>.svg. Do not edit those
// files by hand: change the node's texts (or APP_* below) and run this again.
const fs = require("fs"), path = require("path");
const { load, swapAll } = require("./load.cjs");
const APP = path.resolve(__dirname, "../..");
const d = load();
const LANGS = ["en", "ceb", "fil"];

// Terms that the app shows in Help & terms, in this order.
const ORDER = ["guide", "peis", "pga", "gal", "seismograph", "bandpass", "alarm", "event", "peak", "events", "total", "axes", "trend", "analytics", "outlook", "health"];

// Terms of the admin pages: opened with their own (i), not listed as chips.
const ADMIN = ["nodeStatus", "location", "specs", "summary", "estimator"];

// "page" / "website" -> "app" (all languages), after the web's own sentence swaps.
const webSwap = new Map(d.web.WEB_REPLACE);
const toApp = (v) => {
  v = swapAll(v, webSwap);
  const words = (s) => s.replace(/\bweb page\b/g, "app").replace(/\b(page|website)\b/g, "app").replace(/\bPage\b/g, "App");
  const walk = (x) => typeof x === "string" ? words(x) : Array.isArray(x) ? x.map(walk)
    : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, y]) => [k, walk(y)])) : x;
  return walk(v);
};

// App-only sentences (Bisaya/Filipino: drafts, a native speaker must check them).
const ALARM_SOUND = {
  en: "The app sounds the alarm by itself while it is open. Keep the sound of your phone on.",
  ceb: "Mopatunog ang app og alarma sa kaugalingon samtang abri kini. Ayaw palonga ang tingog sa imong cellphone.",
  fil: "Kusang nagpapatunog ng alarma ang app habang bukas ito. Huwag patayin ang tunog ng iyong cellphone.",
};
const APP_TECH = {
  seismograph: ["The node's waveform from Firebase /wave: about 50 samples/s (mean of 10 samples at 500 Hz), 0.1–25 Hz band-passed, sent every 2 s, last 10 minutes. Drawn as a min/max envelope per pixel; Combined = |a| of the band-passed vector, drawn ±. Each trace scales itself (±gal label). Downloaded only while it is on the screen (about 2.5 MB an hour).",
    "Channel codes (SEED style): H = high sample rate, N = accelerometer, Z / N / E = direction. A code such as BHZ is a broadband seismometer, which this node is not. HNN = Y and HNE = X are true north and east only if the board is mounted that way."],
  alarm: ["Rule: the 2 newest Firebase readings, from consecutive 2-s windows (≤ 4.5 s apart), both ≥ PEIS IV (≥ 12.9 gal), checked only for new readings ≤ 30 s old. The node's own dashboard uses 2 of the last 3 one-second readings. The alarm closes 60 s after the last qualifying reading; 'I'm safe' closes it until a higher level or 2 minutes later.",
    "The app must be open (or still running in the background). A fully closed app gets no alarm: that would need push messages (Firebase Cloud Messaging + Cloud Functions)."],
  health: ["OFFLINE when Firebase is not connected, or the newest reading in /readings is more than 60 s old (or in the future) by the server's clock. Checked every 5 s."],
  peak: ["Highest-PGA event among the events in Firebase /events (STA/LTA trigger confirmed by ≥ 3 s of sustained shaking on the node). Single-second spikes such as knocks are not events."],
  axes: ["Calibrated X/Y/Z (six-position calibration) at the strongest sample of each 2-s window, gravity included."],
  analytics: ["PGA statistics over the loaded readings (up to 500, one per 2 s); event counts over Firebase /events (the newest 200)."],
  events: ["Records in Firebase /events, one per event detected by the node (kept forever on the node)."],
};
// The other offline.* phrases come from the web app (webTexts.ts, WEB_DICT).
const APP_DICT = {
  en: {
    "offline.service.text": "Your internet works, but the app cannot connect to the data server. Wait a few minutes. Or try a different network.",
    "offline.local": "Are you on the Wi-Fi of the sensor? Open this address in your browser:",
    "offline.retry": "The app tries again automatically.",
    "offline.last": "Last reading",
    "offline.never": "No reading received yet",
    "setup.title": "The app is not set up",
    "setup.text": "This copy of the app has no server settings. Ask the team for the correct app file.",
    "lang": "Language",
  },
  ceb: {
    "offline.service.text": "Naay internet ang imong device, apan dili makakonektar ang app sa data server. Paghulat og pipila ka minuto. O sulayi ang laing network.",
    "offline.local": "Naka-konektar ka ba sa Wi-Fi sa sensor? Ablihi kini nga address sa imong browser:",
    "offline.retry": "Mosulay pag-usab ang app sa kaugalingon.",
    "offline.last": "Katapusang reading",
    "offline.never": "Wala pay nadawat nga reading",
    "setup.title": "Wala pa ma-set up ang app",
    "setup.text": "Kini nga kopya sa app walay setting sa server. Pangayo sa team og saktong file sa app.",
    "lang": "Pinulongan",
  },
  fil: {
    "offline.service.text": "May internet ang iyong device, pero hindi makakonekta ang app sa data server. Maghintay ng ilang minuto. O subukan ang ibang network.",
    "offline.local": "Nakakonekta ka ba sa Wi-Fi ng sensor? Buksan ang address na ito sa iyong browser:",
    "offline.retry": "Kusang susubok ulit ang app.",
    "offline.last": "Huling reading",
    "offline.never": "Wala pang natatanggap na reading",
    "setup.title": "Hindi pa naka-set up ang app",
    "setup.text": "Walang setting ng server ang kopyang ito ng app. Humingi sa team ng tamang file ng app.",
    "lang": "Wika",
  },
};

const TERMS = toApp(d.TERMS);
for (const [k, tech] of Object.entries(d.web.WEB_TECH)) if (TERMS[k]) TERMS[k].tech = tech;
for (const [k, tech] of Object.entries(APP_TECH)) TERMS[k].tech = tech;
const TR = toApp(d.TR);
const fixAlarm = (body, lang) => {
  const i = body.findIndex((s) => /\b(app|touch|hikapa|pindutin)\b/i.test(s) && /(sound|tunog|patunog)/i.test(s));
  if (i < 0) throw new Error("alarm sound sentence not found: " + lang);
  body[i] = ALARM_SOUND[lang];
};
fixAlarm(TERMS.alarm.body, "en");
for (const l of ["ceb", "fil"]) fixAlarm(TR[l].alarm.body, l);

const out = { order: ORDER, felt: d.FELT, terms: {}, dict: {} };
for (const l of LANGS) {
  out.terms[l] = {};
  for (const k of [...ORDER, ...ADMIN]) {
    const en = TERMS[k];
    const local = l === "en" ? {} : TR[l]?.[k] ?? {};
    out.terms[l][k] = { ...en, ...local, tech: en.tech ?? [], scale: Boolean(en.scale) };
  }
  out.dict[l] = { ...toApp(d.DICT[l]), ...toApp(d.web.WEB_DICT[l] ?? {}), ...APP_DICT[l] };
}
const left = JSON.stringify(out).match(/[^."]*\b(page|website)\b[^."]*/gi);
if (left) console.warn("still mentions page/website:", left);
fs.mkdirSync(path.join(APP, "assets/i18n"), { recursive: true });
fs.writeFileSync(path.join(APP, "assets/i18n/texts.json"), JSON.stringify(out, null, 1) + "\n");

// Bantay: one stand-alone SVG per pose (<use> inlined; flutter_svg has no <symbol>),
// from the web app's resolved sprite (Seismic-web/src/i18n/bantaySprite.ts).
const sprite = JSON.parse(fs.readFileSync(path.join(APP, "../Seismic-web/src/i18n/bantaySprite.ts"), "utf8").match(/BANTAY_SPRITE = (".*");/)[1]);
const group = (id) => sprite.match(new RegExp(`<g id="${id}">([\\s\\S]*?)</g>`))[1];
const parts = { "bantay-body": group("bantay-body"), "bantay-eyes": group("bantay-eyes") };
fs.mkdirSync(path.join(APP, "assets/bantay"), { recursive: true });
let n = 0;
for (const m of sprite.matchAll(/<symbol id="bantay-(\w+)" viewBox="([^"]+)">([\s\S]*?)<\/symbol>/g)) {
  const inner = m[3].replace(/<use href="#([\w-]+)"\/>/g, (_, id) => `<g>${parts[id]}</g>`);
  const [, , w, h] = m[2].split(" ");
  fs.writeFileSync(path.join(APP, `assets/bantay/${m[1]}.svg`),
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${m[2]}" width="${w}" height="${h}">${inner}</svg>\n`);
  n++;
}
console.log("texts.json:", ORDER.length, "terms x", LANGS.length, "languages; bantay poses:", n);

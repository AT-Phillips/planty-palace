/**
 * Launch-readiness test: a whole day of pretend users against the real backend
 * code and security rules, on this computer.
 *
 *   cd functions && npm run build && cd ..
 *   firebase emulators:exec --only firestore --project demo-thicket \
 *     "node tool/launch_test/simulate.js 3000 launch"
 *
 * Nothing here can reach the live project or spend a real allowance: it stops
 * unless Firestore is the local emulator, and every outside service is a
 * stand-in that enforces that service's published free limits.
 *
 * What it can't show: Google's own speed and scaling, or real networks.
 */
const path = require("path");
const root = path.join(__dirname, "../..");
const lib = (f) => path.join(root, "functions/lib", f);
const fromFunctions = (m) => require(require.resolve(m, { paths: [path.join(root, "functions")] }));

const HOST = process.env.FIRESTORE_EMULATOR_HOST;
const PROJECT = "demo-thicket"; // "demo-" projects can't exist online
if (!HOST || !/^(127\.0\.0\.1|localhost|\[::1\]):/.test(HOST)) {
  console.error("Refusing to run: Firestore is not the local emulator.");
  process.exit(1);
}
process.env.GCLOUD_PROJECT = PROJECT;
for (const k of ["PLANTNET_API_KEY", "PERENUAL_API_KEY", "OPENWEATHER_API_KEY"]) process.env[k] = "fake";

const users = +process.argv[2] || 200;
const scenario = process.argv[3] || "ordinary"; // or "launch": everyone joins today

// --- Repeatable randomness ---------------------------------------------------
let seed = 7;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const normal = () => Math.sqrt(-2 * Math.log(rnd() || 1e-9)) * Math.cos(2 * Math.PI * rnd());

// --- A clock that can be moved on a minute at a time ---------------------------
const realNow = Date.now.bind(Date);
const day0 = Date.UTC(2027, 0, 11);
let shift = day0 - realNow();
Date.now = () => realNow() + shift;

// --- Stand-ins for the outside services ----------------------------------------
const outside = { weather: [0, 0], identify: [0, 0], species: [0, 0] }; // [answered, refused]
let minuteCalls = 0, busiest = 0;
const PERENUAL_DAY = 100, PLANTNET_DAY = 500, WEATHER_MINUTE = 60;
const realFetch = globalThis.fetch;
const reply = (status, body) => new Response(JSON.stringify(body), { status });
globalThis.fetch = async (url, options) => {
  const u = String(url);
  if (u.startsWith(`http://${HOST}/`)) return realFetch(url, options);
  await new Promise((r) => setTimeout(r, 15)); // long enough for others to ask the same thing
  if (u.includes("openweathermap.org")) {
    busiest = Math.max(busiest, ++minuteCalls);
    if (minuteCalls > WEATHER_MINUTE) { outside.weather[1]++; return reply(429, {}); }
    outside.weather[0]++;
    return reply(200, { main: { temp: 20 }, weather: [{ main: "Clear", icon: "01d" }] });
  }
  if (u.includes("plantnet.org")) {
    if (outside.identify[0] >= PLANTNET_DAY) { outside.identify[1]++; return reply(429, {}); }
    outside.identify[0]++;
    return reply(200, { results: [{ score: 0.9, species: { scientificNameWithoutAuthor: "Monstera deliciosa", commonNames: ["Monstera"] } }] });
  }
  if (u.includes("perenual.com")) {
    if (outside.species[0] >= PERENUAL_DAY) { outside.species[1]++; return reply(429, {}); }
    outside.species[0]++;
    return reply(200, { data: [{ id: 1, common_name: "Some plant", scientific_name: ["Planta exempli"] }] });
  }
  throw new Error("Unexpected address: " + u.split("?")[0]);
};

const storage = require.resolve("firebase-admin/storage", { paths: [path.join(root, "functions")] });
require.cache[storage] = { id: storage, filename: storage, loaded: true, exports: {
  getStorage: () => ({ bucket: () => ({ file: () => ({ download: async () => [Buffer.alloc(8)], delete: async () => {} }) }) }),
} };
const { initializeApp } = fromFunctions("firebase-admin/app");
const { getFirestore } = fromFunctions("firebase-admin/firestore");
if (!fromFunctions("firebase-admin/app").getApps().length) initializeApp({ projectId: PROJECT });
const db = getFirestore();
const quiet = fromFunctions("firebase-functions").logger;
quiet.info = quiet.warn = quiet.error = () => {};
const { identifyPlant } = require(lib("identify.js"));
const { fetchWeather } = require(lib("weather.js"));
const { searchSpecies } = require(lib("perenual.js"));

// --- The phone's side, through the security rules -------------------------------
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
const token = (uid) => `${b64({ alg: "none", typ: "JWT" })}.${b64({ sub: uid, user_id: uid, iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT, iat: Math.floor(realNow() / 1000) - 60, exp: Math.floor(realNow() / 1000) + 3600, auth_time: 1, firebase: { sign_in_provider: "anonymous", identities: {} } })}.`;
const base = `http://${HOST}/v1/projects/${PROJECT}/databases/(default)/documents`;
const names = `projects/${PROJECT}/databases/(default)/documents`;
const used = { reads: 0, writes: 0, denied: 0, errors: 0 };
const times = [];
async function call(uid, address, body) {
  const t = performance.now();
  const r = await realFetch(address, { method: body ? "POST" : "GET", headers: { Authorization: `Bearer ${token(uid)}`, "Content-Type": "application/json" }, body: body && JSON.stringify(body) });
  times.push(performance.now() - t);
  if (r.status === 403) used.denied++; else if (!r.ok) { used.errors++; if (used.errors < 4) console.error(r.status, (await r.text()).slice(0, 200)); return null; }
  return r.json();
}
const list = async (uid, owner, what) => {
  const r = await call(uid, `${base}/users/${owner}/${what}?pageSize=300`);
  const docs = r?.documents ?? [];
  used.reads += Math.max(1, docs.length);
  return docs;
};
const value = (v) => typeof v === "number" ? { integerValue: v } : { stringValue: v };
const write = async (uid, writes) => {
  used.writes += writes.length;
  return call(uid, `${base}:commit`, { writes: writes.map(([doc, fields]) => ({ update: { name: `${names}/users/${uid}/${doc}`, fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, value(v)])) }, updateMask: { fieldPaths: Object.keys(fields) } })) });
};

/** What PlantStore.load asks for. */
async function openApp(u) {
  const [, plants] = await Promise.all([list(u.id, u.id, "gardens"), list(u.id, u.id, "plants")]);
  used.reads += 1; // today's care log
  if (u.wantsWeather) await ask("weather", fetchWeather, u, { lat: u.lat + normal() * 0.002, lon: u.lon + normal() * 0.002 });
  return plants;
}
const asked = {};
async function ask(name, fn, u, data) {
  const a = (asked[name] ??= { ok: 0, failed: 0, codes: {} });
  try { await fn.run({ data, auth: { uid: u.id, token: {} }, rawRequest: {} }); a.ok++; return true; }
  catch (e) { a.failed++; const c = e.code ?? e.message; a.codes[c] = (a.codes[c] ?? 0) + 1; return false; }
}

// --- The people ------------------------------------------------------------------
const metros = Array.from({ length: 250 }, () => [26 + rnd() * 21, -122 + rnd() * 50]);
const weights = metros.map((_, i) => 1 / (i + 4)); const total = weights.reduce((a, b) => a + b);
const metro = () => { let r = rnd() * total; for (let i = 0; i < metros.length; i++) if ((r -= weights[i]) < 0) return metros[i]; return metros[0]; };
const people = Array.from({ length: users }, (_, i) => {
  const [lat, lon] = metro();
  return { id: `user${i}`, lat: lat + normal() * 0.15, lon: lon + normal() * 0.15, wantsWeather: rnd() < 0.7, plants: rnd() < 0.1 ? int(25, 60) : int(2, 14) };
});

const plan = Array.from({ length: 1440 }, () => []);
const at = (minute, job) => plan[Math.max(0, Math.min(1439, Math.floor(minute)))].push(job);
/** Reminders go out at 9:00 unless changed, so most people open the app then. */
const morning = () => (rnd() < 0.55 ? 540 - Math.log(rnd() || 1e-9) * 12 : 420 + rnd() * 900);

async function addPlants(u, n) {
  await openApp(u);
  await write(u.id, [["gardens/g", { name: "My Plants" }]]);
  for (let i = 0; i < n; i++) {
    if (rnd() < 0.4) await ask("identify", identifyPlant, u, { imagePath: `identify_temp/${u.id}/${i}.jpg`, organ: "auto" });
    // The app's own library answers nearly everything; the rest go online.
    else if (rnd() < 0.08) await ask("species", searchSpecies, u, { query: `rare plant ${int(1, 400)}` });
    await write(u.id, [[`plants/p${i}`, { name: `Plant ${i}`, species: "Ficus lyrata", gardenId: "g", wateringIntervalDays: 7 }]]);
  }
}
async function dailyVisit(u) {
  const plants = await openApp(u);
  const due = plants.slice(0, Math.ceil(plants.length / 7));
  if (due.length) await write(u.id, due.flatMap((d, i) => [[`plants/${d.name.split("/").pop()}`, { lastWatered: "2027-01-11" }], [`care_log/l${i}`, { plantId: d.name.split("/").pop(), type: "watering", wateredAt: "2027-01-11" }]]));
  if (rnd() < 0.05) await ask("identify", identifyPlant, u, { imagePath: `identify_temp/${u.id}/x.jpg`, organ: "auto" });
}

(async () => {
  await realFetch(`http://${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: "DELETE" });
  if (scenario === "launch") {
    for (const u of people) at(480 + rnd() * 840, () => addPlants(u, Math.min(u.plants, 8)));
  } else {
    const w = db.bulkWriter();
    for (const u of people) {
      w.set(db.doc(`users/${u.id}/gardens/g`), { name: "My Plants" });
      for (let i = 0; i < u.plants; i++) w.set(db.doc(`users/${u.id}/plants/p${i}`), { name: `Plant ${i}`, wateringIntervalDays: 7 });
    }
    await w.close();
    for (const u of people) if (rnd() < 0.6) { at(morning(), () => dailyVisit(u)); if (rnd() < 0.4) at(420 + rnd() * 900, () => openApp(u)); }
  }
  const began = realNow();
  for (const jobs of plan) {
    minuteCalls = 0;
    for (let i = 0; i < jobs.length; i += 100) await Promise.all(jobs.slice(i, i + 100).map((j) => j()));
    shift += 60000;
  }
  const honest = { ...used };
  // Everyone tries to read a stranger's plants.
  const before = used.denied;
  for (let i = 0; i < users; i += 100) await Promise.all(people.slice(i, i + 100).map((u, k) => list(u.id, `user${(i + k + 1) % users}`, "plants")));
  times.sort((a, b) => a - b);
  console.log(`\n=== ${users} users, ${scenario} day (${((realNow() - began) / 1000).toFixed(0)} s to run) ===`);
  console.log(`Database: ${honest.reads} reads, ${honest.writes} writes, ${honest.errors} errors, ${honest.denied} wrongly refused`);
  console.log(`Snooping: ${used.denied - before} of ${users} attempts refused`);
  for (const [k, a] of Object.entries(asked)) console.log(`${k}: ${a.ok} worked, ${a.failed} failed ${JSON.stringify(a.codes)}; outside calls ${outside[k][0]} answered, ${outside[k][1]} refused`);
  console.log(`Weather: busiest minute ${busiest} calls (limit ${WEATHER_MINUTE})`);
  console.log(`Local request time: half under ${times[times.length >> 1].toFixed(0)} ms, 99% under ${times[Math.floor(times.length * 0.99)].toFixed(0)} ms`);
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });

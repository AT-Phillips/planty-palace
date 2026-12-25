import * as assert from "assert";
import "./test-setup";
import * as sinon from "sinon";
import { getFirestore } from "firebase-admin/firestore";
import { Allowance, PLANT_ID, PLANTNET } from "./guard";
import { identifyPhoto } from "./identify";
import { backupIsOn, parsePlantIdResults, plantIdApiKey } from "./plantid";

const db = getFirestore();
const on: Allowance = { service: "plantid", everyone: 4, each: 3, eachWhenBusy: 3 };
const photo = async () => Buffer.from("photo");
const day = () => new Date().toISOString().slice(0, 10);

const answer = {
  access_token: "tok/1",
  result: {
    is_plant: { binary: true },
    classification: {
      suggestions: [
        { name: "Ficus lyrata", probability: 0.1, details: { common_names: null } },
        { name: "Monstera deliciosa", probability: 0.8, details: { common_names: ["Swiss cheese plant"] } },
      ],
    },
  },
};

const plantNetIsUsedUp = () =>
  db.collection("usage_limits").doc(`plantnet_${day()}`).set({ count: PLANTNET.everyone });

/** Stands in for both services, so nothing real is ever asked. */
function fakeServices(plantNet: number, plantId = 201) {
  const calls: string[] = [];
  sinon.stub(globalThis, "fetch").callsFake(async (input, init) => {
    const url = String(input);
    calls.push(`${init?.method} ${url.split("?")[0]}`);
    if (url.includes("plantnet")) return new Response(JSON.stringify({ results: [] }), { status: plantNet });
    if (init?.method === "DELETE") return new Response("", { status: 202 });
    assert.strictEqual((init?.headers as Record<string, string>)["Api-Key"], "backup-key");
    assert.deepStrictEqual(JSON.parse(String(init?.body)), { images: [Buffer.from("photo").toString("base64")] });
    return new Response(JSON.stringify(answer), { status: plantId });
  });
  return calls;
}

const ask = (uid: string, key: string | null = "backup-key") =>
  identifyPhoto(db, uid, photo, "auto", "net-key", key, on);
const refused = (e: { code: string }) => e.code === "resource-exhausted";

describe("the Plant.id backup", () => {
  afterEach(async () => {
    sinon.restore();
    const docs = await db.collection("usage_limits").listDocuments();
    await Promise.all(docs.map((d) => d.delete()));
  });

  it("is switched off, and needs no key to deploy", () => {
    assert.strictEqual(PLANT_ID.everyone, 0);
    assert.strictEqual(backupIsOn, false);
    assert.strictEqual(plantIdApiKey, null);
  });

  it("asks nobody when it is off and PlantNet is used up", async () => {
    await plantNetIsUsedUp();
    const calls = fakeServices(200);
    await assert.rejects(ask("a", null), refused);
    await assert.rejects(identifyPhoto(db, "a", photo, "auto", "net-key", "backup-key"), refused);
    assert.deepStrictEqual(calls, []);
  });

  it("is left alone while PlantNet has some left", async () => {
    const calls = fakeServices(200);
    await ask("a");
    assert.deepStrictEqual(calls, ["POST https://my-api.plantnet.org/v2/identify/all"]);
  });

  it("answers once PlantNet is used up, then has the photo deleted", async () => {
    await plantNetIsUsedUp();
    const calls = fakeServices(200);
    const result = await ask("a");
    assert.deepStrictEqual(result[0], {
      scientificName: "Monstera deliciosa",
      commonName: "Swiss cheese plant",
      score: 0.8,
    });
    assert.deepStrictEqual(calls, [
      "POST https://plant.id/api/v3/identification",
      "DELETE https://plant.id/api/v3/identification/tok%2F1",
    ]);
  });

  it("steps in when PlantNet itself says it is used up, but not when it is down", async () => {
    fakeServices(429);
    assert.strictEqual((await ask("a")).length, 2);
    sinon.restore();
    const calls = fakeServices(500);
    await assert.rejects(ask("a"), (e: { code: string }) => e.code === "unavailable");
    assert.strictEqual(calls.length, 1);
  });

  it("isn't for someone who has only used their own share", async () => {
    await db.collection("usage_limits").doc(`plantnet_${day()}_a`).set({ count: PLANTNET.each });
    const calls = fakeServices(200);
    await assert.rejects(ask("a"), refused);
    assert.deepStrictEqual(calls, []);
  });

  it("never goes past its daily cap, for one person or for everyone", async () => {
    await plantNetIsUsedUp();
    const calls = fakeServices(200);
    const results = [];
    for (const uid of ["a", "a", "a", "a", "b", "b"]) results.push(await ask(uid).then(() => true, refused));
    const asked = calls.filter((c) => c.startsWith("POST"));
    assert.strictEqual(asked.length, 4);
    assert.strictEqual(results.length, 6);
  });

  it("says used up when the credits have run out", async () => {
    await plantNetIsUsedUp();
    fakeServices(200, 429);
    await assert.rejects(ask("a"), refused);
  });

  it("reads a photo without a plant as no match", () => {
    assert.deepStrictEqual(parsePlantIdResults({ result: { is_plant: { binary: false } } }), []);
    assert.deepStrictEqual(parsePlantIdResults({}), []);
  });
});

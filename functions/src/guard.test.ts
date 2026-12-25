import * as assert from "assert";
import "./test-setup";
import { getFirestore } from "firebase-admin/firestore";
import { Allowance, searchText, spend } from "./guard";
import { cachedFetch, normalizeKey } from "./cache";
import { fetchWeather, geocodeCity } from "./weather";
import { fetchSpeciesDetail, searchSpecies } from "./perenual";
import { searchPestsDiseases } from "./pests";
import { identifyPlant } from "./identify";

const db = getFirestore();
const allowance: Allowance = { service: "test", everyone: 10, each: 4, eachWhenBusy: 1 };

const used = async (uid: string, times: number) => {
  let ok = 0;
  for (let i = 0; i < times; i++) {
    try {
      await spend(db, uid, allowance);
      ok++;
    } catch (e) {
      assert.strictEqual((e as { code: string }).code, "resource-exhausted");
    }
  }
  return ok;
};

describe("spend", () => {
  afterEach(async () => {
    const docs = await db.collection("usage_limits").listDocuments();
    await Promise.all(docs.map((d) => d.delete()));
  });

  it("stops one person at their own limit", async () => {
    assert.strictEqual(await used("a", 6), 4);
  });

  it("gives each person less once half is gone, and nobody more than there is", async () => {
    assert.strictEqual((await used("a", 6)) + (await used("b", 6)), 5);
    let rest = 0;
    for (const uid of ["c", "d", "e", "f", "g", "h", "i"]) rest += await used(uid, 3);
    assert.strictEqual(rest, 5);
  });

  it("holds when many people ask at once", async () => {
    const results = await Promise.allSettled(
      Array.from({ length: 20 }, (_, i) => spend(db, `u${i}`, allowance))
    );
    const all = (await db.collection("usage_limits").get()).docs.filter((d) => !d.id.includes("_u"));
    const spent = all[0].data().count as number;
    assert.ok(spent <= 10);
    assert.strictEqual(results.filter((r) => r.status === "fulfilled").length, spent);
  });
});

describe("callers", () => {
  it("must be signed in, for every function", async () => {
    for (const fn of [fetchWeather, geocodeCity, searchSpecies, fetchSpeciesDetail, searchPestsDiseases, identifyPlant]) {
      await assert.rejects(
        async () => fn.run({ data: { lat: 1, lon: 1, id: 1, query: "x", imagePath: "x" } } as never),
        (e: { code: string }) => e.code === "unauthenticated"
      );
    }
  });
});

describe("searches", () => {
  it("needs a letter or digit, and stops at 100 characters", () => {
    assert.strictEqual(searchText("  !!  "), null);
    assert.strictEqual(searchText({ a: 1 }), null);
    assert.strictEqual(searchText("x".repeat(500))?.length, 100);
  });

  it("keeps other alphabets apart in the cache", () => {
    assert.notStrictEqual(normalizeKey("\u0444\u0438\u043a\u0443\u0441"), normalizeKey("\u0440\u043e\u0437\u0430"));
  });

  it("asks once when many want the same thing together", async () => {
    let calls = 0;
    await Promise.all(
      Array.from({ length: 30 }, () =>
        cachedFetch(db, "test_cache", "together", 60000, async () => {
          calls++;
          await new Promise((r) => setTimeout(r, 200));
          return { ok: true };
        })
      )
    );
    await db.collection("test_cache").doc("together").delete();
    assert.strictEqual(calls, 1);
  });
});

import * as assert from "assert";
import * as sinon from "sinon";
import "./test-setup";
import { getFirestore } from "firebase-admin/firestore";
import { MAX_LIVE_REQUESTS_PER_RUN, RequestBudget, runSeed } from "./seed";

const db = getFirestore();
const queries = Array.from({ length: 40 }, (_, i) => `seed test ${i}`);

function reply(body: unknown, status = 200, remaining = "90"): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "x-ratelimit-remaining": remaining },
  });
}

async function clearCaches() {
  for (const name of ["species_search_cache", "species_detail_cache"]) {
    const snapshot = await db.collection(name).get();
    await Promise.all(snapshot.docs.map((d) => d.ref.delete()));
  }
}

describe("runSeed", () => {
  beforeEach(clearCaches);
  afterEach(async () => {
    sinon.restore();
    await clearCaches();
  });

  it("never exceeds its request budget, and resumes on the next run", async () => {
    const stub = sinon.stub(globalThis, "fetch").callsFake(async () => reply({ data: [] }));

    const first = await runSeed(db, "k", queries);
    assert.strictEqual(stub.callCount, MAX_LIVE_REQUESTS_PER_RUN);
    assert.strictEqual(first.stoppedEarly, true);

    await runSeed(db, "k", queries);
    const third = await runSeed(db, "k", queries);
    assert.strictEqual(third.stoppedEarly, false);
    assert.strictEqual(stub.callCount, queries.length);
  });

  it("stops at the first 429, even when stale entries hide the error", async () => {
    for (const q of queries) {
      await db
        .collection("species_search_cache")
        .doc(q.replace(/ /g, "_"))
        .set({ data: [], cachedAt: 0 });
    }
    const stub = sinon.stub(globalThis, "fetch").callsFake(async () => reply({}, 429, "0"));

    const result = await runSeed(db, "k", queries);
    assert.strictEqual(stub.callCount, 1);
    assert.strictEqual(result.stoppedEarly, true);
  });

  it("keeps the response that reported the quota running low", async () => {
    sinon.stub(globalThis, "fetch").callsFake(async () => reply({ data: [] }, 200, "5"));

    await runSeed(db, "k", queries);
    assert.ok((await db.collection("species_search_cache").doc("seed_test_0").get()).exists);
  });

  it("skips details for species the free tier does not serve", async () => {
    const stub = sinon
      .stub(globalThis, "fetch")
      .callsFake(async () => reply({ data: [{ id: 9001 }, { id: 12 }] }));

    await runSeed(db, "k", ["seed test 0"]);
    assert.strictEqual(stub.callCount, 2);
    assert.match(String(stub.secondCall.args[0]), /details\/12\?/);
  });
});

describe("RequestBudget", () => {
  it("refuses to make a request once spent", async () => {
    const stub = sinon.stub(globalThis, "fetch").callsFake(async () => reply({}));
    try {
      const budget = new RequestBudget(1);
      await budget.request("https://example.com");
      await assert.rejects(budget.request("https://example.com"), /budget/);
      assert.strictEqual(stub.callCount, 1);
    } finally {
      sinon.restore();
    }
  });
});

import * as assert from "assert";
import "./test-setup";
import { isOwnTempUpload, parseIdentifyResults } from "./identify";

describe("parseIdentifyResults", () => {
  it("maps PlantNet's result shape, sorts by score desc, and caps at 5", () => {
    const raw = {
      results: [
        { score: 0.2, species: { scientificNameWithoutAuthor: "Low Score" } },
        {
          score: 0.9,
          species: {
            scientificNameWithoutAuthor: "Monstera deliciosa",
            commonNames: ["Swiss cheese plant"],
          },
        },
        { score: 0.1, species: { scientificNameWithoutAuthor: "A" } },
        { score: 0.1, species: { scientificNameWithoutAuthor: "B" } },
        { score: 0.1, species: { scientificNameWithoutAuthor: "C" } },
        { score: 0.1, species: { scientificNameWithoutAuthor: "D" } },
      ],
    };
    const suggestions = parseIdentifyResults(raw);
    assert.strictEqual(suggestions.length, 5);
    assert.strictEqual(suggestions[0].scientificName, "Monstera deliciosa");
    assert.strictEqual(suggestions[0].commonName, "Swiss cheese plant");
    assert.strictEqual(suggestions[0].score, 0.9);
  });

  it("returns an empty array when there are no results", () => {
    assert.deepStrictEqual(parseIdentifyResults({}), []);
  });
});

describe("isOwnTempUpload", () => {
  it("accepts only the caller's own temp uploads", () => {
    assert.ok(isOwnTempUpload("identify_temp/alice/1.jpg", "alice"));
    assert.ok(!isOwnTempUpload("identify_temp/bob/1.jpg", "alice"));
    assert.ok(!isOwnTempUpload("identify_temp/alice2/1.jpg", "alice"));
    assert.ok(!isOwnTempUpload("plant_photos/alice/p1/1.jpg", "alice"));
    assert.ok(!isOwnTempUpload(42, "alice"));
  });
});

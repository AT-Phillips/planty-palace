import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { PLANT_ID } from "./guard";
import type { PlantSuggestion } from "./identify";

/**
 * Plant.id, the paid backup for photo IDs. It is only asked once PlantNet's
 * free 500 for the day are gone, and only while [PLANT_ID] allows any at all.
 *
 * Before switching it on, their terms (kindwise.com/terms-and-conditions, v4)
 * need two things the app doesn't do yet:
 * - 17.5: they may use the photos for good, to train their software and to show
 *   to other customers. Deleting a photo doesn't undo that, so the privacy
 *   policy has to say so, and people should be able to say no.
 * - 6.15: results need a clear warning that they come from AI, may be wrong,
 *   and mustn't be relied on for eating, foraging or medical decisions.
 *
 * Then: buy prepaid credits (the free trial ends after 30 days), run
 * `firebase functions:secrets:set PLANT_ID_API_KEY`, set `everyone` in
 * guard.ts above 0, update the test that says it is off, and deploy.
 */
export const backupIsOn = PLANT_ID.everyone > 0;

// Only declared when it is on: deploying a secret that hasn't been set fails.
export const plantIdApiKey = backupIsOn ? defineSecret("PLANT_ID_API_KEY") : null;

const API = "https://plant.id/api/v3/identification";

export function parsePlantIdResults(data: Record<string, unknown>): PlantSuggestion[] {
  const result = (data.result as Record<string, unknown> | undefined) ?? {};
  if ((result.is_plant as { binary?: boolean } | undefined)?.binary === false) return [];
  const suggestions =
    ((result.classification as Record<string, unknown> | undefined)?.suggestions as
      | Record<string, unknown>[]
      | undefined) ?? [];
  return suggestions
    .map((s) => {
      const names = (s.details as { common_names?: string[] | null } | null | undefined)?.common_names;
      return {
        scientificName: s.name?.toString() ?? "Unknown",
        commonName: names && names.length > 0 ? names[0] : null,
        score: typeof s.probability === "number" ? s.probability : 0,
      };
    })
    .sort((a, b) => b.score - a.score)
    .slice(0, 5);
}

/** Asks Plant.id, then has it delete the photo, which it would otherwise keep
 * for six months. Returns null if it couldn't answer. */
export async function askPlantId(photo: Buffer, key: string): Promise<PlantSuggestion[] | null> {
  const headers = { "Api-Key": key };
  try {
    const response = await fetch(`${API}?details=common_names&language=en`, {
      method: "POST",
      headers: { ...headers, "Content-Type": "application/json" },
      body: JSON.stringify({ images: [photo.toString("base64")] }),
      signal: AbortSignal.timeout(25_000),
    });
    if (!response.ok) {
      // 429 is how it says the credits have run out.
      const body = (await response.text().catch(() => "")).slice(0, 300);
      logger.error("Plant.id failed", { status: response.status, body });
      return null;
    }
    const data = (await response.json()) as Record<string, unknown>;
    if (typeof data.access_token === "string") await forget(data.access_token, headers);
    return parsePlantIdResults(data);
  } catch (e) {
    logger.error("Plant.id failed", { error: String(e) });
    return null;
  }
}

async function forget(token: string, headers: Record<string, string>): Promise<void> {
  try {
    const response = await fetch(`${API}/${encodeURIComponent(token)}`, {
      method: "DELETE",
      headers,
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) logger.error("Plant.id kept a photo", { status: response.status });
  } catch (e) {
    logger.error("Plant.id kept a photo", { error: String(e) });
  }
}

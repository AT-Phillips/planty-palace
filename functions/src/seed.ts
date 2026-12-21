import { onRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions";
import { Firestore, getFirestore } from "firebase-admin/firestore";
import { cachedFetch, normalizeKey } from "./cache";
import { perenualApiKey } from "./secrets";
import { parseSearchResults, parseDetail } from "./perenual";
import { COMMON_SPECIES_QUERIES } from "./common_species";

const THIRTY_DAYS_MS = 30 * 24 * 60 * 60 * 1000;
const PERENUAL_BASE = "https://perenual.com/api/v2";

// Perenual's free tier is 100 requests/day total, shared with real app
// traffic. Each run may therefore make only a small, fixed number of live
// requests, leaving the rest of the day's quota for people using the app.
// Fully refreshing the list takes about 300 requests per 30-day cache window,
// so a daily run of 15 keeps everything warm with room to spare.
export const MAX_LIVE_REQUESTS_PER_RUN = 15;

// Also stop if real traffic has already used most of today's quota.
const MIN_REMAINING_QUOTA_TO_CONTINUE = 40;

// The free tier only serves details for species IDs up to this one. Asking
// for a higher ID always fails, and would waste a request on every run.
export const MAX_FREE_SPECIES_ID = 3000;

/** Tracks what one seed run may still spend against Perenual. */
export class RequestBudget {
  used = 0;
  private stopped = false;

  constructor(private readonly max: number) {}

  get exhausted(): boolean {
    return this.stopped || this.used >= this.max;
  }

  /**
   * Performs one live request. Exhaustion is recorded here rather than only
   * thrown, because cachedFetch swallows errors when it has a stale entry to
   * serve - a thrown "quota reached" would never get back to the seed loop.
   */
  async request(uri: string): Promise<unknown> {
    if (this.exhausted) throw new Error("Seed request budget reached");
    this.used++;
    const response = await fetch(uri);

    const header = response.headers.get("x-ratelimit-remaining");
    if (response.status === 429 || (header && Number(header) < MIN_REMAINING_QUOTA_TO_CONTINUE)) {
      this.stopped = true;
    }
    if (!response.ok) throw new Error(`Perenual returned ${response.status}`);
    return response.json();
  }
}

export interface SeedRunResult {
  total: number;
  liveRequests: number;
  stoppedEarly: boolean;
  results: Record<string, string>;
}

/**
 * Pre-populates the shared species cache for common houseplants/trees/
 * flowers, so these don't wait for organic traffic to become fast and
 * Perenual-quota-free. Safe to call repeatedly/on a schedule: fresh cache
 * entries cost nothing, so each run picks up where the last one stopped.
 */
export async function runSeed(
  db: Firestore,
  apiKey: string,
  queries: string[] = COMMON_SPECIES_QUERIES
): Promise<SeedRunResult> {
  const budget = new RequestBudget(MAX_LIVE_REQUESTS_PER_RUN);
  const results: Record<string, string> = {};
  let stoppedEarly = false;

  for (const query of queries) {
    if (budget.exhausted) {
      stoppedEarly = true;
      break;
    }

    try {
      const summaries = await cachedFetch(
        db,
        "species_search_cache",
        normalizeKey(query),
        THIRTY_DAYS_MS,
        async () =>
          parseSearchResults(
            await budget.request(
              `${PERENUAL_BASE}/species-list?key=${apiKey}&q=${encodeURIComponent(query)}`
            )
          )
      );

      const top = summaries.find((s) => s.id <= MAX_FREE_SPECIES_ID);
      if (top) {
        await cachedFetch(
          db,
          "species_detail_cache",
          String(top.id),
          THIRTY_DAYS_MS,
          async () =>
            parseDetail(
              (await budget.request(
                `${PERENUAL_BASE}/species/details/${top.id}?key=${apiKey}`
              )) as Record<string, unknown>
            )
        );
      }

      results[query] = `ok (${summaries.length} results)`;
    } catch (err) {
      results[query] = `error: ${(err as Error).message}`;
    }
  }

  return { total: queries.length, liveRequests: budget.used, stoppedEarly, results };
}

/**
 * Manual trigger for `runSeed` - not part of the public app surface, gated
 * by a random token (set via functions/.env, SEED_ADMIN_TOKEN) rather than
 * public auth, since it's an occasional admin operation. Mainly useful for
 * an on-demand run outside the daily schedule below.
 */
export const seedCommonSpecies = onRequest(
  { secrets: [perenualApiKey], timeoutSeconds: 300 },
  async (req, res) => {
    const token = req.get("x-admin-token");
    if (!token || token !== process.env.SEED_ADMIN_TOKEN) {
      res.status(403).json({ error: "Forbidden" });
      return;
    }
    res.status(200).json(await runSeed(getFirestore(), perenualApiKey.value()));
  }
);

/** Tops up the cache a little every day, refreshing entries as their 30-day
 * freshness window elapses. The name still says "Weekly" because renaming a
 * deployed function means deleting it and creating another. */
export const seedCommonSpeciesWeekly = onSchedule(
  {
    schedule: "every day 06:00",
    timeZone: "America/Chicago",
    secrets: [perenualApiKey],
    timeoutSeconds: 300,
  },
  async () => {
    const result = await runSeed(getFirestore(), perenualApiKey.value());
    logger.info("Species cache seed complete", result);
  }
);

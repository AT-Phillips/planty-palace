import { Firestore, Timestamp } from "firebase-admin/firestore";
import { CallableRequest, HttpsError } from "firebase-functions/v2/https";

/** The caller's id. Every install signs in, if only as a guest, so a call
 * without one isn't from the app. */
export function requireUser(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign-in required.");
  return uid;
}

/** A typed search, trimmed, or null if there is nothing to look up. */
export function searchText(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim().slice(0, 100);
  return /[\p{L}\p{N}]/u.test(text) ? text : null;
}

/** What one outside service may be used for in a day. */
export interface Allowance {
  service: string;
  /** For everyone together: a little under what the service allows. */
  everyone: number;
  /** For one person. */
  each: number;
  /** For one person once half of [everyone] is gone, so that a few people
   * can't use it all up. */
  eachWhenBusy: number;
}

/** Nothing left today. [forEveryone] tells a service that has run out from a
 * person who has had their own share. */
export class UsedUp extends HttpsError {
  constructor(readonly forEveryone: boolean) {
    super("resource-exhausted", "Daily limit reached. Try again tomorrow.");
  }
}

/**
 * Takes one use out of today's allowance, or throws `resource-exhausted`.
 *
 * Days are UTC, which is when PlantNet and Perenual reset theirs. The records
 * carry an expiry date, and Firestore deletes them after it.
 */
export async function spend(db: Firestore, uid: string, allowance: Allowance): Promise<void> {
  const today = new Date().toISOString().slice(0, 10);
  const limits = db.collection("usage_limits");
  const everyone = limits.doc(`${allowance.service}_${today}`);
  const mine = limits.doc(`${allowance.service}_${today}_${uid}`);
  const expireAt = Timestamp.fromMillis(Date.now() + 3 * 24 * 60 * 60 * 1000);

  // Once it's all gone, say so without joining the queue to count it.
  const soFar = (await everyone.get()).data()?.count as number | undefined;
  if ((soFar ?? 0) >= allowance.everyone) throw new UsedUp(true);

  await db.runTransaction(
    async (tx) => {
      const [all, own] = await tx.getAll(everyone, mine);
      const allUsed = (all.data()?.count as number | undefined) ?? 0;
      const ownUsed = (own.data()?.count as number | undefined) ?? 0;
      const busy = allUsed >= allowance.everyone / 2;
      if (allUsed >= allowance.everyone) throw new UsedUp(true);
      if (ownUsed >= (busy ? allowance.eachWhenBusy : allowance.each)) throw new UsedUp(false);
      tx.set(everyone, { count: allUsed + 1, expireAt });
      tx.set(mine, { count: ownUsed + 1, expireAt });
    },
    { maxAttempts: 10 }
  );
}

/** Perenual's free plan is 100 requests a day. The nightly top-up of the cache
 * may use 15 of them, and this leaves it room. */
export const PERENUAL: Allowance = { service: "perenual", everyone: 80, each: 20, eachWhenBusy: 5 };

/** PlantNet's free plan is 500 a day. */
export const PLANTNET: Allowance = { service: "plantnet", everyone: 490, each: 50, eachWhenBusy: 8 };

/** The paid backup for PlantNet, in plantid.ts. 0 for everyone is off: it is
 * never asked, so it can't cost anything. */
export const PLANT_ID: Allowance = { service: "plantid", everyone: 0, each: 3, eachWhenBusy: 1 };

/** City searches. OpenWeatherMap allows far more; this only stops abuse. */
export const CITIES: Allowance = { service: "cities", everyone: 5000, each: 40, eachWhenBusy: 20 };

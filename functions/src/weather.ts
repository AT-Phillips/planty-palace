import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { getFirestore } from "firebase-admin/firestore";
import { cachedFetch, normalizeKey } from "./cache";
import { CITIES, requireUser, searchText, spend } from "./guard";
import { openWeatherApiKey } from "./secrets";

const ONE_HOUR_MS = 60 * 60 * 1000;
const NINETY_DAYS_MS = 90 * 24 * 60 * 60 * 1000;

export interface WeatherResult {
  tempCelsius: number;
  condition: string;
  iconCode: string;
}

/** The middle of the ~10 km square a place is in. Everyone in it shares one
 * result, and nobody's exact position is stored or passed on. */
export function gridCell(lat: number, lon: number): [number, number] {
  return [Math.round(lat * 10) / 10, Math.round(lon * 10) / 10];
}

export function gridKey(lat: number, lon: number): string {
  return gridCell(lat, lon).join("_");
}

export function parseWeather(data: Record<string, unknown>): WeatherResult {
  const main = (data.main as Record<string, unknown> | undefined) ?? {};
  const weather = ((data.weather as Record<string, unknown>[] | undefined) ?? [])[0] ?? {};
  return {
    tempCelsius: typeof main.temp === "number" ? main.temp : 0,
    condition: (weather.main as string | undefined)?.toString() ?? "",
    iconCode: (weather.icon as string | undefined)?.toString() ?? "",
  };
}

async function fetchWeatherLive(lat: number, lon: number, apiKey: string): Promise<WeatherResult> {
  const uri = `https://api.openweathermap.org/data/2.5/weather?lat=${lat}&lon=${lon}&appid=${apiKey}&units=metric`;
  const response = await fetch(uri);
  if (!response.ok) {
    // Surface OWM's actual error body (e.g. "Invalid API key" vs a
    // subscription/quota block message) - never the URI, which contains the
    // key itself.
    const body = await response.text().catch(() => "");
    throw new Error(`OpenWeatherMap returned ${response.status}: ${body}`);
  }
  return parseWeather((await response.json()) as Record<string, unknown>);
}

export const fetchWeather = onCall({ secrets: [openWeatherApiKey] }, async (request) => {
  requireUser(request);
  const { lat: exactLat, lon: exactLon } = request.data ?? {};
  if (!(Math.abs(exactLat) <= 90) || !(Math.abs(exactLon) <= 180)) {
    throw new HttpsError("invalid-argument", "lat and lon are required.");
  }
  const [lat, lon] = gridCell(Number(exactLat), Number(exactLon));

  try {
    return await cachedFetch(
      getFirestore(),
      "weather_cache",
      gridKey(lat, lon),
      ONE_HOUR_MS,
      () => fetchWeatherLive(lat, lon, openWeatherApiKey.value())
    );
  } catch (err) {
    logger.error("fetchWeather failed", { error: (err as Error).message });
    throw new HttpsError("unavailable", "Weather is unavailable right now.");
  }
});

export interface GeocodingResult {
  name: string;
  state: string | null;
  country: string;
  lat: number;
  lon: number;
}

export function parseGeocodingResults(raw: unknown): GeocodingResult[] {
  const results = (raw as Record<string, unknown>[] | undefined) ?? [];
  return results.map((entry) => ({
    name: (entry.name as string | undefined) ?? "",
    state: (entry.state as string | undefined) ?? null,
    country: (entry.country as string | undefined) ?? "",
    lat: entry.lat as number,
    lon: entry.lon as number,
  }));
}

/** Thrown when a (possibly retried) geocoding query genuinely has no
 * matches, so callers can distinguish "no results" from a real failure and
 * skip caching it - see cachedFetch, which would otherwise persist an empty
 * array for the full TTL. */
export class NoGeocodingResultsError extends Error {
  constructor(query: string) {
    super(`No geocoding results for "${query}"`);
    this.name = "NoGeocodingResultsError";
  }
}

// Matches a plain "City, ST" query: comma-separated, with a 2-letter
// alphabetic second part (a US state code, not a country code).
const US_STATE_QUERY = /^[^,]+,\s*[A-Za-z]{2}$/;

async function fetchGeocodingOnce(query: string, apiKey: string): Promise<GeocodingResult[]> {
  const uri = `https://api.openweathermap.org/geo/1.0/direct?q=${encodeURIComponent(query)}&limit=5&appid=${apiKey}`;
  const response = await fetch(uri);
  if (!response.ok) {
    const body = await response.text().catch(() => "");
    throw new Error(`OpenWeatherMap geocoding returned ${response.status}: ${body}`);
  }
  return parseGeocodingResults(await response.json());
}

/**
 * OWM's Direct Geocoding endpoint only recognizes a 2-letter US state code
 * as the middle segment of a 3-part "city,state,country" query - a 2-part
 * "City, ST" query makes OWM read "ST" as an invalid country code and
 * legitimately return zero results. Retry with an explicit ",US" appended
 * in that case before giving up.
 */
export async function fetchGeocodingLive(query: string, apiKey: string): Promise<GeocodingResult[]> {
  let results = await fetchGeocodingOnce(query, apiKey);
  if (results.length === 0 && US_STATE_QUERY.test(query)) {
    results = await fetchGeocodingOnce(`${query},US`, apiKey);
  }
  if (results.length === 0) {
    throw new NoGeocodingResultsError(query);
  }
  return results;
}

// City coordinates are effectively static - a much longer freshness window
// than live weather is appropriate here.
export const geocodeCity = onCall({ secrets: [openWeatherApiKey] }, async (request) => {
  const uid = requireUser(request);
  const query = searchText(request.data?.query);
  if (!query) return [];

  try {
    const results = await cachedFetch(
      getFirestore(),
      "geocoding_cache",
      normalizeKey(query),
      NINETY_DAYS_MS,
      async () => {
        await spend(getFirestore(), uid, CITIES);
        return fetchGeocodingLive(query, openWeatherApiKey.value());
      }
    );
    return results;
  } catch (err) {
    if (err instanceof NoGeocodingResultsError) {
      return [];
    }
    if (err instanceof HttpsError) throw err;
    logger.error("geocodeCity failed", { error: (err as Error).message });
    throw new HttpsError("unavailable", "City search is unavailable right now.");
  }
});

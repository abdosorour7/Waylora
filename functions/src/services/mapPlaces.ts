import { distanceKm } from './tripBuilder.js';
import { selectPlaces, type Place } from './tourismContext.js';

/**
 * Extra Cairo and Giza places from a map database (OpenTripMap, or Geoapify as
 * a fallback), added to the curated dataset so the assistant can suggest more
 * than the pilot places. They have no verified prices: trips show their
 * tickets as unknown.
 */
export interface PlaceSource {
  /** Never throws: on failure returns the last good list, or none. */
  places(): Promise<Place[]>;
}

export const AREAS = [
  // Downtown, Islamic Cairo, the Citadel and Coptic Cairo.
  { area: 'cairo' as const, lat: 30.0444, lng: 31.2357, radiusM: 9_000, max: 30 },
  { area: 'giza' as const, lat: 29.9792, lng: 31.1342, radiusM: 7_000, max: 10 },
];
export type Area = (typeof AREAS)[number];

/** Two map entries this close are the same place under another spelling. */
const SAME_PLACE_KM = 0.08;

export interface CacheOptions {
  now?: () => number;
  ttlMs?: number;
  /** After a failure, wait this long before trying again. */
  retryAfterMs?: number;
  onError?: (error: unknown) => void;
}

/** Fetches every area, keeps the result for a day, and survives failures. */
export abstract class CachedPlaceSource implements PlaceSource {
  private cached: Place[] = [];
  private validUntil = 0;
  private inFlight: Promise<Place[]> | null = null;

  constructor(private readonly cache: CacheOptions) {}

  /** Places for one area, best first. */
  protected abstract fetchArea(area: Area): Promise<Place[]>;

  async places(): Promise<Place[]> {
    const now = (this.cache.now ?? Date.now)();
    if (now < this.validUntil) return this.cached;
    this.inFlight ??= this.refresh(now).finally(() => {
      this.inFlight = null;
    });
    return this.inFlight;
  }

  private async refresh(now: number): Promise<Place[]> {
    try {
      const lists = await Promise.all(AREAS.map(async (a) => dedupe(await this.fetchArea(a)).slice(0, a.max)));
      this.cached = dedupe(lists.flat());
      this.validUntil = now + (this.cache.ttlMs ?? 24 * 60 * 60 * 1000);
    } catch (error) {
      this.cache.onError?.(error);
      this.validUntil = now + (this.cache.retryAfterMs ?? 5 * 60 * 1000);
    }
    return this.cached;
  }
}

/** Map data is untrusted text: one line, no markup, bounded length. */
export function clean(value: unknown, max = 80): string | null {
  if (typeof value !== 'string') return null;
  const text = value.replace(/[\r\n\t<>]+/g, ' ').replace(/\s+/g, ' ').trim();
  return text ? text.slice(0, max) : null;
}

const nameKey = (name: string) =>
  name
    .toLowerCase()
    .replace(/^the /, '')
    .replace(/[^a-z0-9؀-ۿ]+/g, ' ')
    .trim();

/**
 * Drops map places that a curated place covers (the Sphinx is inside the
 * Pyramids ticket), repeats of a name, and entries a few metres from one
 * already kept (the same building spelled two ways). Order is kept.
 */
export function dedupe(places: Place[]): Place[] {
  const curated = selectPlaces();
  const names = new Set(curated.flatMap((p) => [p.name, ...p.aliases].map(nameKey)));
  const kept: Place[] = [];
  for (const p of places) {
    if (names.has(nameKey(p.name))) continue;
    if (kept.some((k) => k.id === p.id || distanceKm(k, p) < SAME_PLACE_KM)) continue;
    if (curated.some((c) => distanceKm(c, p) < c.coversKm)) continue;
    names.add(nameKey(p.name));
    kept.push(p);
  }
  return kept;
}

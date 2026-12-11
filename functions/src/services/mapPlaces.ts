import { distanceKm } from './tripBuilder.js';
import { selectPlaces, type Place } from './tourismContext.js';

/**
 * Places around any city in Egypt from a map database (OpenTripMap, or
 * Geoapify as a fallback), added to the curated Cairo and Giza dataset so the
 * assistant can plan anywhere in the country. They have no verified prices:
 * trips show their tickets as unknown.
 */
export interface PlaceSource {
  /**
   * Places around `city` (a key from cityKey), best first. Null when the city
   * is not a place in Egypt. Never throws: on a failure, the last good list or none.
   */
  places(city: string): Promise<Place[] | null>;
}

export interface Area {
  area: string;
  lat: number;
  lng: number;
  radiusM: number;
  max: number;
}

/** Greater Cairo is one destination: the curated places are in both cities. */
export const GREATER_CAIRO = ['cairo', 'giza'];
const GREATER_CAIRO_AREAS: Area[] = [
  // Downtown, Islamic Cairo, the Citadel and Coptic Cairo.
  { area: 'cairo', lat: 30.0444, lng: 31.2357, radiusM: 9_000, max: 30 },
  { area: 'giza', lat: 29.9792, lng: 31.1342, radiusM: 7_000, max: 10 },
];
/** Other cities: one circle around the city centre. Luxor's West Bank is within 6 km. */
const CITY_RADIUS_M = 12_000;
const CITY_MAX = 35;

/** Lower-case English city name with common spellings folded, e.g. "Sharm" → "sharm el sheikh". */
export function cityKey(name: string): string {
  const key = name
    .toLowerCase()
    .replace(/[^a-z]+/g, ' ')
    .trim()
    .replace(/^(el|al) /, '');
  return CITY_SPELLINGS[key] ?? key;
}

const CITY_SPELLINGS: Record<string, string> = {
  alex: 'alexandria',
  iskandariya: 'alexandria',
  sharm: 'sharm el sheikh',
  'sharm al sheikh': 'sharm el sheikh',
  'sharm elsheikh': 'sharm el sheikh',
  ghardaqa: 'hurghada',
  fayum: 'fayoum',
  faiyum: 'fayoum',
  gouna: 'el gouna',
  'port saeed': 'port said',
  siwa: 'siwa',
  'siwa oasis': 'siwa',
  'saint catherine': 'saint catherine',
  'st catherine': 'saint catherine',
};

/**
 * Egyptian cities named in a message, so the right places can be loaded before
 * the model runs. Only a hint: when the model names another city, the server
 * loads that one and asks again.
 */
const CITY_NAMES: [RegExp, string][] = [
  [/\b(cairo)\b|القاهر[ةه]/i, 'cairo'],
  [/\b(giza)\b|الجيز[ةه]|الهرم|الأهرامات|الاهرامات/i, 'giza'],
  [/\b(alexandria|alex)\b|الإسكندري[ةه]|الاسكندري[ةه]|إسكندري[ةه]|اسكندري[ةه]/i, 'alexandria'],
  [/\b(luxor)\b|الأقصر|الاقصر/i, 'luxor'],
  [/\b(aswan)\b|أسوان|اسوان/i, 'aswan'],
  [/\b(abu simbel)\b|أبو سمبل|ابو سمبل/i, 'abu simbel'],
  [/\b(hurghada)\b|الغردق[ةه]/i, 'hurghada'],
  [/\b(sharm)\b|شرم/i, 'sharm el sheikh'],
  [/\b(dahab)\b|دهب/i, 'dahab'],
  [/\b(siwa)\b|سيو[ةه]/i, 'siwa'],
  [/\b(fayoum|faiyum|fayum)\b|الفيوم/i, 'fayoum'],
  [/\b(port said)\b|بورسعيد|بور سعيد/i, 'port said'],
  [/\b(ismailia)\b|الإسماعيلي[ةه]|الاسماعيلي[ةه]/i, 'ismailia'],
  [/\b(marsa alam)\b|مرسى علم|مرسي علم/i, 'marsa alam'],
  [/\b(el gouna|gouna)\b|الجون[ةه]/i, 'el gouna'],
  [/\b(minya)\b|المنيا/i, 'minya'],
  [/\b(suez)\b|السويس/i, 'suez'],
  [/\b(taba)\b|طابا/i, 'taba'],
  [/\b(nuweiba)\b|نويبع/i, 'nuweiba'],
  [/\b(saint catherine|st catherine)\b|سانت كاترين/i, 'saint catherine'],
  [/\b(marsa matrouh|matrouh)\b|مطروح/i, 'marsa matrouh'],
  [/\b(sohag)\b|سوهاج/i, 'sohag'],
  [/\b(qena)\b|قنا(?![؀-ۿ])/i, 'qena'],
  [/\b(assiut|asyut)\b|أسيوط|اسيوط/i, 'assiut'],
  [/\b(mansoura)\b|المنصور[ةه]/i, 'mansoura'],
  [/\b(tanta)\b|طنطا/i, 'tanta'],
];

/** The first Egyptian city the text names, or null. */
export function cityInText(text: string): string | null {
  let best: { at: number; city: string } | null = null;
  for (const [pattern, city] of CITY_NAMES) {
    const at = text.search(pattern);
    if (at >= 0 && (!best || at < best.at)) best = { at, city };
  }
  return best?.city ?? null;
}

/** Two destinations that share places: Cairo and Giza are one. */
export function sameDestination(a: string, b: string): boolean {
  return a === b || (GREATER_CAIRO.includes(a) && GREATER_CAIRO.includes(b));
}

/** Whether a place can be visited on a trip to `destination`. */
export function placeInDestination(place: Place, destination: string): boolean {
  return sameDestination(place.area, destination);
}

/** Two map entries this close are the same place under another spelling. */
const SAME_PLACE_KM = 0.08;
const MAX_CITIES_CACHED = 100;

export interface CacheOptions {
  now?: () => number;
  ttlMs?: number;
  /** After a failure, wait this long before trying again. */
  retryAfterMs?: number;
  onError?: (error: unknown) => void;
}

interface Entry {
  places: Place[] | null;
  validUntil: number;
}

/** Geocodes a city, fetches its places, keeps them a day per city, and survives failures. */
export abstract class CachedPlaceSource implements PlaceSource {
  private readonly cache = new Map<string, Entry>();
  private readonly inFlight = new Map<string, Promise<Place[] | null>>();

  constructor(private readonly cacheOptions: CacheOptions) {}

  /** The centre of a city in Egypt, or null if there is no such city. Throws on network errors. */
  protected abstract geocode(city: string): Promise<{ lat: number; lng: number } | null>;

  /** Places for one area, best first. */
  protected abstract fetchArea(area: Area): Promise<Place[]>;

  async places(city: string): Promise<Place[] | null> {
    const key = GREATER_CAIRO.includes(city) ? 'cairo' : city;
    const now = (this.cacheOptions.now ?? Date.now)();
    const hit = this.cache.get(key);
    if (hit && now < hit.validUntil) return hit.places;
    let pending = this.inFlight.get(key);
    if (!pending) {
      pending = this.refresh(key, now, hit).finally(() => this.inFlight.delete(key));
      this.inFlight.set(key, pending);
    }
    return pending;
  }

  private async refresh(key: string, now: number, previous: Entry | undefined): Promise<Place[] | null> {
    let places: Place[] | null;
    try {
      const areas = await this.areasFor(key);
      places = areas
        ? dedupe((await Promise.all(areas.map(async (a) => dedupe(await this.fetchArea(a)).slice(0, a.max)))).flat())
        : null;
      this.store(key, { places, validUntil: now + (this.cacheOptions.ttlMs ?? 24 * 60 * 60 * 1000) });
    } catch (error) {
      this.cacheOptions.onError?.(error);
      // Keep what we had; a city never loaded is treated as found with no places.
      places = previous?.places ?? [];
      this.store(key, { places, validUntil: now + (this.cacheOptions.retryAfterMs ?? 5 * 60 * 1000) });
    }
    return places;
  }

  private async areasFor(key: string): Promise<Area[] | null> {
    if (key === 'cairo') return GREATER_CAIRO_AREAS;
    const centre = await this.geocode(key);
    return centre ? [{ area: key, ...centre, radiusM: CITY_RADIUS_M, max: CITY_MAX }] : null;
  }

  private store(key: string, entry: Entry) {
    this.cache.delete(key);
    this.cache.set(key, entry);
    if (this.cache.size > MAX_CITIES_CACHED) this.cache.delete(this.cache.keys().next().value!);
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

import { createHash } from 'node:crypto';
import { distanceKm } from './tripBuilder.js';
import { parsePlace, selectPlaces, type Place } from './tourismContext.js';

/**
 * Extra Cairo and Giza places from Geoapify (OpenStreetMap data), added to the
 * curated dataset so the assistant can suggest more than the pilot places.
 * They have no verified prices: the trip shows their tickets as unknown.
 */

const AREAS = [
  { area: 'cairo' as const, lat: 30.0444, lng: 31.2357, radiusM: 9_000 },
  { area: 'giza' as const, lat: 29.9792, lng: 31.1342, radiusM: 6_000 },
];

const CATEGORIES = ['tourism.sights', 'tourism.attraction', 'entertainment.museum', 'heritage', 'leisure.park'].join(',');

/** Per area; together they stay small enough for the prompt. */
const PER_AREA = 25;
/** A map place this close to a curated one is treated as the same place. */
const DUPLICATE_KM = 0.3;

export interface PlaceSource {
  /** Never throws: on failure returns the last good list, or none. */
  places(): Promise<Place[]>;
}

export interface GeoapifyOptions {
  apiKey: string;
  fetchFn?: typeof fetch;
  now?: () => number;
  ttlMs?: number;
  /** After a failure, wait this long before trying again. */
  retryAfterMs?: number;
  timeoutMs?: number;
  onError?: (error: unknown) => void;
}

export class GeoapifyPlaceSource implements PlaceSource {
  private cached: Place[] = [];
  private validUntil = 0;
  private inFlight: Promise<Place[]> | null = null;

  constructor(private readonly options: GeoapifyOptions) {}

  async places(): Promise<Place[]> {
    const now = (this.options.now ?? Date.now)();
    if (now < this.validUntil) return this.cached;
    this.inFlight ??= this.refresh(now).finally(() => {
      this.inFlight = null;
    });
    return this.inFlight;
  }

  private async refresh(now: number): Promise<Place[]> {
    try {
      const lists = await Promise.all(AREAS.map((a) => this.fetchArea(a)));
      this.cached = dedupe(lists.flat());
      this.validUntil = now + (this.options.ttlMs ?? 24 * 60 * 60 * 1000);
    } catch (error) {
      this.options.onError?.(error);
      this.validUntil = now + (this.options.retryAfterMs ?? 5 * 60 * 1000);
    }
    return this.cached;
  }

  private async fetchArea(a: (typeof AREAS)[number]): Promise<Place[]> {
    const url = new URL('https://api.geoapify.com/v2/places');
    url.searchParams.set('categories', CATEGORIES);
    url.searchParams.set('filter', `circle:${a.lng},${a.lat},${a.radiusM}`);
    url.searchParams.set('bias', `proximity:${a.lng},${a.lat}`);
    url.searchParams.set('limit', String(PER_AREA * 2)); // unnamed and duplicate results are dropped
    url.searchParams.set('lang', 'en');
    url.searchParams.set('apiKey', this.options.apiKey);
    const res = await (this.options.fetchFn ?? fetch)(url, {
      signal: AbortSignal.timeout(this.options.timeoutMs ?? 5_000),
    });
    if (!res.ok) throw new Error(`Geoapify ${res.status}`);
    const body = (await res.json()) as { features?: { properties?: Record<string, unknown> }[] };
    return (body.features ?? [])
      .map((f) => toPlace(f.properties ?? {}, a.area))
      .filter((p): p is Place => p !== null)
      .slice(0, PER_AREA);
  }
}

/** Short, stable id for the model; the full Geoapify id travels in the trip. */
export function shortId(geoapifyId: string): string {
  return `g_${createHash('sha256').update(geoapifyId).digest('hex').slice(0, 10)}`;
}

/** Map data is untrusted text: one line, bounded length. */
function clean(value: unknown, max = 80): string | null {
  if (typeof value !== 'string') return null;
  const text = value.replace(/[\r\n\t<>]+/g, ' ').replace(/\s+/g, ' ').trim();
  return text ? text.slice(0, max) : null;
}

export function toPlace(props: Record<string, unknown>, area: 'cairo' | 'giza'): Place | null {
  const geoapifyId = clean(props.place_id, 300);
  const raw = (props.datasource as { raw?: Record<string, unknown> } | undefined)?.raw ?? {};
  const name = clean(raw['name:en']) ?? clean(props.name);
  const lat = props.lat;
  const lng = props.lon;
  if (!geoapifyId || !name || typeof lat !== 'number' || typeof lng !== 'number') return null;

  const categories = Array.isArray(props.categories) ? props.categories.map(String).join(',') : '';
  const category = categories.includes('museum')
    ? 'Museums'
    : /park|garden|natural/.test(categories)
      ? 'Nature'
      : 'History';

  return parsePlace({
    id: shortId(geoapifyId),
    name,
    nameAr: clean(raw['name:ar']) ?? clean(props.name) ?? name,
    aliases: [],
    area,
    category,
    description: '',
    address: clean(props.formatted, 160) ?? '',
    lat: Math.round(lat * 1e5) / 1e5,
    lng: Math.round(lng * 1e5) / 1e5,
    indoor: category === 'Museums',
    geoapifyId,
    ticket: { currency: 'EGP', status: 'unknown', source: null, retrievedAt: null },
    openingHours: {
      value: clean(raw.opening_hours, 120),
      status: raw.opening_hours ? 'estimated' : 'unknown',
      source: null,
      retrievedAt: null,
    },
  });
}

/** Drops map places that are curated places, and repeats of the same name. */
export function dedupe(places: Place[]): Place[] {
  const curated = selectPlaces();
  const seenNames = new Set(curated.map((p) => p.name.toLowerCase().replace(/^the /, '')));
  const seenIds = new Set<string>();
  return places.filter((p) => {
    const key = p.name.toLowerCase().replace(/^the /, '');
    if (seenIds.has(p.id) || seenNames.has(key)) return false;
    if (curated.some((c) => distanceKm(c, p) < DUPLICATE_KM)) return false;
    seenIds.add(p.id);
    seenNames.add(key);
    return true;
  });
}

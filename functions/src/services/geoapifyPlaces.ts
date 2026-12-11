import { createHash } from 'node:crypto';
import { CachedPlaceSource, clean, type Area, type CacheOptions } from './mapPlaces.js';
import { parsePlace, type Place } from './tourismContext.js';

/** Fallback map source when there is no OpenTripMap key; it has no popularity ranking. */

const CATEGORIES = ['entertainment.museum', 'tourism.attraction', 'heritage', 'religion.place_of_worship', 'leisure.park'].join(',');

export interface GeoapifyOptions extends CacheOptions {
  apiKey: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
}

export class GeoapifyPlaceSource extends CachedPlaceSource {
  constructor(private readonly options: GeoapifyOptions) {
    super(options);
  }

  protected async fetchArea(a: Area): Promise<Place[]> {
    const url = new URL('https://api.geoapify.com/v2/places');
    url.searchParams.set('categories', CATEGORIES);
    url.searchParams.set('filter', `circle:${a.lng},${a.lat},${a.radiusM}`);
    url.searchParams.set('limit', String(a.max * 3)); // unnamed and duplicate results are dropped
    url.searchParams.set('lang', 'en');
    url.searchParams.set('apiKey', this.options.apiKey);
    const res = await (this.options.fetchFn ?? fetch)(url, {
      signal: AbortSignal.timeout(this.options.timeoutMs ?? 5_000),
    });
    if (!res.ok) throw new Error(`Geoapify ${res.status}`);
    const body = (await res.json()) as { features?: { properties?: Record<string, unknown> }[] };
    return (body.features ?? []).map((f) => toPlace(f.properties ?? {}, a.area)).filter((p): p is Place => p !== null);
  }
}

/** Short, stable id for the model; the full Geoapify id travels in the trip. */
export function shortId(geoapifyId: string): string {
  return `g_${createHash('sha256').update(geoapifyId).digest('hex').slice(0, 10)}`;
}

export function toPlace(props: Record<string, unknown>, area: 'cairo' | 'giza'): Place | null {
  const externalId = clean(props.place_id, 300);
  const raw = (props.datasource as { raw?: Record<string, unknown> } | undefined)?.raw ?? {};
  const name = clean(raw['name:en']) ?? clean(props.name);
  const lat = props.lat;
  const lng = props.lon;
  if (!externalId || !name || typeof lat !== 'number' || typeof lng !== 'number') return null;

  const categories = Array.isArray(props.categories) ? props.categories.map(String).join(',') : '';
  const category = categories.includes('museum')
    ? 'Museums'
    : /park|garden|natural/.test(categories)
      ? 'Nature'
      : 'History';

  return parsePlace({
    id: shortId(externalId),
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
    externalId,
    externalSource: 'geoapify',
    ticket: { currency: 'EGP', status: 'unknown', source: null, retrievedAt: null },
    openingHours: {
      value: clean(raw.opening_hours, 120),
      status: raw.opening_hours ? 'estimated' : 'unknown',
      source: null,
      retrievedAt: null,
    },
  });
}

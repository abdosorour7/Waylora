import { CachedPlaceSource, clean, type Area, type CacheOptions } from './mapPlaces.js';
import { parsePlace, type Place } from './tourismContext.js';

/**
 * Main map source: OpenTripMap ranks places by how notable they are
 * (rate 3, or 7 for "3h": also a cultural heritage site), so the list is
 * sights a visitor would plan for rather than every statue and square.
 * It has English names only; the model writes Arabic names itself.
 */

const KINDS = ['museums', 'historic', 'architecture', 'religion', 'natural'].join(',');
/** Kinds that match the filter above but are not places to visit. */
const SKIP_KINDS = /skyscrapers|urban_environment|other_buildings_and_structures/;

export interface OpenTripMapOptions extends CacheOptions {
  apiKey: string;
  fetchFn?: typeof fetch;
  timeoutMs?: number;
}

interface OtmPlace {
  xid?: unknown;
  name?: unknown;
  rate?: unknown;
  kinds?: unknown;
  dist?: unknown;
  point?: { lat?: unknown; lon?: unknown };
}

export class OpenTripMapPlaceSource extends CachedPlaceSource {
  constructor(private readonly options: OpenTripMapOptions) {
    super(options);
  }

  protected async geocode(city: string): Promise<{ lat: number; lng: number } | null> {
    const url = new URL('https://api.opentripmap.com/0.1/en/places/geoname');
    url.searchParams.set('name', city);
    url.searchParams.set('country', 'EG');
    url.searchParams.set('apikey', this.options.apiKey);
    const res = await this.get(url);
    // Unknown names come back as 404 with status NOT_FOUND.
    if (res.status === 404) return null;
    if (!res.ok) throw new Error(`OpenTripMap geoname ${res.status}`);
    const body = (await res.json()) as { status?: unknown; country?: unknown; lat?: unknown; lon?: unknown };
    if (body.status !== 'OK' || body.country !== 'EG' || typeof body.lat !== 'number' || typeof body.lon !== 'number') return null;
    return { lat: body.lat, lng: body.lon };
  }

  private get(url: URL) {
    return (this.options.fetchFn ?? fetch)(url, { signal: AbortSignal.timeout(this.options.timeoutMs ?? 5_000) });
  }

  protected async fetchArea(a: Area): Promise<Place[]> {
    const url = new URL('https://api.opentripmap.com/0.1/en/places/radius');
    url.searchParams.set('radius', String(a.radiusM));
    url.searchParams.set('lon', String(a.lng));
    url.searchParams.set('lat', String(a.lat));
    url.searchParams.set('kinds', KINDS);
    url.searchParams.set('rate', '3'); // the most notable tier (3 and 3h)
    url.searchParams.set('limit', '150');
    url.searchParams.set('format', 'json');
    url.searchParams.set('apikey', this.options.apiKey);
    const res = await this.get(url);
    if (!res.ok) throw new Error(`OpenTripMap ${res.status}`);
    const body = (await res.json()) as unknown;
    if (!Array.isArray(body)) throw new Error('OpenTripMap: unexpected response');
    // Heritage sites first, then the closest to the area's centre.
    const ranked = [...(body as OtmPlace[])].sort(
      (x, y) => Number(y.rate ?? 0) - Number(x.rate ?? 0) || Number(x.dist ?? 0) - Number(y.dist ?? 0),
    );
    return ranked.map((p) => toPlace(p, a.area)).filter((p): p is Place => p !== null);
  }
}

/** OpenTripMap xids (W4420397, Q12508, N6272174022) become ids like o_w4420397. */
export function shortId(xid: string): string {
  return `o_${xid.toLowerCase().replace(/[^a-z0-9]/g, '_')}`;
}

export function toPlace(p: OtmPlace, area: string): Place | null {
  const xid = clean(p.xid, 40);
  const name = clean(p.name);
  const lat = p.point?.lat;
  const lng = p.point?.lon;
  const kinds = typeof p.kinds === 'string' ? p.kinds : '';
  if (!xid || !name || typeof lat !== 'number' || typeof lng !== 'number') return null;
  // Lower-case or very short names are usually street labels, not sights.
  if (name.length < 4 || /^[a-z]/.test(name) || SKIP_KINDS.test(kinds)) return null;

  const category = /museums/.test(kinds)
    ? 'Museums'
    : /natural|gardens|parks/.test(kinds)
      ? 'Nature'
      : /religion|mosques|churches|cathedrals|synagogues/.test(kinds)
        ? 'Religious'
        : 'History';

  return parsePlace({
    id: shortId(xid),
    name,
    nameAr: name,
    aliases: [],
    area,
    category,
    description: '',
    address: '',
    lat: Math.round(lat * 1e5) / 1e5,
    lng: Math.round(lng * 1e5) / 1e5,
    indoor: category === 'Museums',
    externalId: xid,
    externalSource: 'opentripmap',
    ticket: { currency: 'EGP', status: 'unknown', source: null, retrievedAt: null },
    openingHours: { value: null, status: 'unknown', source: null, retrievedAt: null },
  });
}

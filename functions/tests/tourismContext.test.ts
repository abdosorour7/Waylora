import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { dataset, formatPlacesForPrompt, getPlace, placesMentionedIn } from '../src/services/tourismContext.js';

describe('placesMentionedIn', () => {
  const ids = (text: string) => placesMentionedIn(text, dataset.places).map((p) => p.id);

  it('finds places by alias, not only by their full name', () => {
    expect(ids('The standard Giza Pyramids ticket does not include entry.')).toEqual(['giza_pyramids']);
    expect(ids('Khan al-Khalili is busy at night')).toEqual(['khan_el_khalili']);
  });

  it('finds Arabic names with attached prefixes and letter variants', () => {
    expect(ids('بالنسبة للمتحف المصري بالتحرير')).toEqual(['egyptian_museum']);
    expect(ids('زيارة الاهرامات الصبح')).toEqual(['giza_pyramids']);
  });

  it('finds nothing in unrelated text', () => {
    expect(ids('What is the weather like in December?')).toEqual([]);
  });
});

const repo = new URL('../../', import.meta.url);
const read = (path: string) => readFileSync(new URL(path, repo), 'utf8');

describe('place dataset', () => {
  const ids = dataset.places.map((p) => p.id);

  it('uses the same ids as the app mock data', () => {
    const dart = read('lib/features/attractions/core/data/datascources/mock_attractions_datasource.dart');
    const appIds = [...dart.matchAll(/id: '([a-z0-9_]+)'/g)].map((m) => m[1]);
    expect(ids.sort()).toEqual(appIds.sort());
  });

  it('matches the prices in assets/data/ticket_prices.json', () => {
    const prices = JSON.parse(read('assets/data/ticket_prices.json')).places;
    for (const [id, entry] of Object.entries<any>(prices)) {
      const place = getPlace(id);
      expect(place, `missing ${id}`).toBeDefined();
      if (entry.free) {
        expect(place!.ticket.free).toBe(true);
        continue;
      }
      const tier = (group: string, label: string) =>
        entry.groups.find((g: any) => g.title === group).tiers.find((t: any) => t.label === label).price;
      expect(place!.ticket.foreignerAdult).toBe(tier('Foreigners', 'Adult'));
      expect(place!.ticket.foreignerStudent).toBe(tier('Foreigners', 'Student'));
      expect(place!.ticket.egyptianAdult).toBe(tier('Egyptians', 'Adult'));
      expect(place!.ticket.egyptianStudent).toBe(tier('Egyptians', 'Student'));
      expect(place!.ticket.source).toBe(entry.source);
    }
  });

  it('marks unknown prices and hours as UNKNOWN in the prompt', () => {
    const text = formatPlacesForPrompt([getPlace('coptic_museum')!]);
    expect(text).toContain('ticket price: UNKNOWN');
    expect(text).toContain('opening hours: UNKNOWN');
  });

  it('labels verified prices with their date', () => {
    const text = formatPlacesForPrompt([getPlace('egyptian_museum')!]);
    expect(text).toContain('foreigner adult 550');
    expect(text).toContain('verified, as of 2026-12');
  });
});

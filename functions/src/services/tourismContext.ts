import { z } from 'zod';
import rawDataset from '../data/places.cairo.json' with { type: 'json' };

const status = z.enum(['verified', 'estimated', 'unknown']);

const placeSchema = z.object({
  id: z.string().regex(/^[a-z0-9_]+$/),
  name: z.string().min(1),
  nameAr: z.string().min(1),
  /** Other common spellings, used to spot places mentioned in a reply. */
  aliases: z.array(z.string().min(2)).default([]),
  area: z.enum(['cairo', 'giza']),
  category: z.string(),
  description: z.string(),
  address: z.string(),
  lat: z.number(),
  lng: z.number(),
  indoor: z.boolean(),
  ticket: z.object({
    currency: z.string(),
    free: z.boolean().optional(),
    foreignerAdult: z.number().optional(),
    foreignerStudent: z.number().optional(),
    egyptianAdult: z.number().optional(),
    egyptianStudent: z.number().optional(),
    status,
    source: z.string().url().nullable(),
    retrievedAt: z.string().nullable(),
  }),
  openingHours: z.object({
    value: z.string().nullable(),
    status,
    source: z.string().url().nullable(),
    retrievedAt: z.string().nullable(),
  }),
});

const datasetSchema = z.object({
  datasetVersion: z.string(),
  places: z.array(placeSchema).min(1),
});

export type Place = z.infer<typeof placeSchema>;

/** Validated at module load so a bad edit to the JSON fails tests and deploys, not users. */
export const dataset = datasetSchema.parse(rawDataset);

const byId = new Map(dataset.places.map((p) => [p.id, p]));
if (byId.size !== dataset.places.length) throw new Error('Duplicate place id in dataset');

export function getPlace(id: string): Place | undefined {
  return byId.get(id);
}

/** All pilot places fit in the prompt; selection by relevance comes when the dataset grows. */
export function selectPlaces(): Place[] {
  return dataset.places;
}

function describeTicket(t: Place['ticket']): string {
  if (t.status === 'unknown') return 'ticket price: UNKNOWN';
  if (t.free) return `ticket: free (${t.status})`;
  const parts = [
    t.foreignerAdult != null && `foreigner adult ${t.foreignerAdult}`,
    t.foreignerStudent != null && `foreigner student ${t.foreignerStudent}`,
    t.egyptianAdult != null && `Egyptian adult ${t.egyptianAdult}`,
    t.egyptianStudent != null && `Egyptian student ${t.egyptianStudent}`,
  ].filter(Boolean);
  return `ticket ${t.currency}: ${parts.join(', ')} (${t.status}, as of ${t.retrievedAt})`;
}

/** Compact, line-per-place text block for the system prompt. */
export function formatPlacesForPrompt(places: Place[]): string {
  return places
    .map((p) =>
      [
        `- id=${p.id} | ${p.name} / ${p.nameAr} | ${p.area} @${p.lat},${p.lng} | ${p.category} | ${p.indoor ? 'indoor' : 'outdoor'}`,
        `  ${p.description}`,
        `  ${describeTicket(p.ticket)}; opening hours: ${p.openingHours.value ?? 'UNKNOWN'} (${p.openingHours.status})`,
      ].join('\n'),
    )
    .join('\n');
}

/** Places whose English or Arabic name appears in a reply, for the `sources` list. */
export function placesMentionedIn(text: string, places: Place[]): Place[] {
  const normalized = normalize(text);
  return places.filter((p) =>
    [p.name.replace(/^the /i, ''), p.nameAr, ...p.aliases].some((name) => normalized.includes(normalize(name))),
  );
}

/** Lower case, hyphens as spaces, and common Arabic letter variants folded. */
function normalize(text: string): string {
  return text
    .toLowerCase()
    .replace(/[-‐–]/g, ' ')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/\s+/g, ' ');
}

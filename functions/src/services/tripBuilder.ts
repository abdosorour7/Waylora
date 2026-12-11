import { randomUUID } from 'node:crypto';
import type { TripPreferences } from '../schemas/chat.js';
import type { Activity, CostSummary, PlaceRef, PlannedDay, TripDay, TripPlan } from '../schemas/trip.js';
import { curatedCatalog, type Place, type PlaceCatalog } from './tourismContext.js';

/** Planning constants. Every number here is an estimate and is labelled as one to the user. */
export const PLANNING = {
  dayStart: 8 * 60,
  dayEnd: 22 * 60,
  /** Straight-line → road distance. */
  roadFactor: 1.3,
  walkMaxKm: 1.0,
  walkKmh: 4.5,
  carKmh: 20,
  carOverheadMinutes: 10,
  /** Ride-hailing estimate per car, EGP. */
  carBaseFare: 20,
  carPerKm: 10,
  peoplePerCar: 4,
} as const;

export type TripInputs = Required<
  Pick<TripPreferences, 'destination' | 'durationDays' | 'travelers' | 'visitorType' | 'budget' | 'currency' | 'budgetScope'>
> &
  Pick<TripPreferences, 'startDate' | 'limitWalking'>;

export type BuildResult = { ok: true; trip: TripPlan } | { ok: false; errors: string[] };

const toMinutes = (t: string) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3, 5));
const toHHMM = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
const roundUp5 = (m: number) => Math.ceil(m / 5) * 5;
const round2 = (n: number) => Math.round(n * 100) / 100;

export function distanceKm(a: Place, b: Place): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.sqrt(h));
}

export function estimateLeg(a: Place, b: Place, travelers: number, limitWalking = false) {
  const km = distanceKm(a, b);
  const roadKm = km * PLANNING.roadFactor;
  const walk = km <= PLANNING.walkMaxKm && !limitWalking;
  if (walk) {
    return { mode: 'walk' as const, km: round2(km), minutes: Math.max(5, roundUp5((roadKm / PLANNING.walkKmh) * 60)), cost: 0 };
  }
  const cars = Math.ceil(travelers / PLANNING.peoplePerCar);
  return {
    mode: 'car' as const,
    km: round2(km),
    minutes: roundUp5((roadKm / PLANNING.carKmh) * 60 + PLANNING.carOverheadMinutes),
    cost: Math.round((PLANNING.carBaseFare + PLANNING.carPerKm * roadKm) * cars),
  };
}

/** Adult ticket for one person, or null when the price is not known. */
export function ticketPerPerson(place: Place, visitorType: 'foreigner' | 'egyptian'): number | null {
  const t = place.ticket;
  if (t.free) return 0;
  if (t.status === 'unknown') return null;
  const price = visitorType === 'foreigner' ? t.foreignerAdult : t.egyptianAdult;
  return price ?? null;
}

/**
 * Turns the model's proposed days into a priced, scheduled, validated trip.
 * Times are reflowed so stops never overlap once travel is counted; costs and
 * budget checks are computed here, never taken from the model.
 */
export function buildTrip(
  planned: PlannedDay[],
  inputs: TripInputs,
  previous?: Pick<TripPlan, 'id' | 'version'> | null,
  catalog: PlaceCatalog = curatedCatalog,
): BuildResult {
  const errors: string[] = [];
  const sortedDays = [...planned].sort((a, b) => a.day - b.day);

  const dayNumbers = sortedDays.map((d) => d.day);
  const expected = Array.from({ length: inputs.durationDays }, (_, i) => i + 1);
  if (dayNumbers.join() !== expected.join()) {
    errors.push(`days must be numbered ${expected.join(', ')} exactly once (got ${dayNumbers.join(', ') || 'none'})`);
  }

  const seen = new Set<string>();
  for (const day of sortedDays) {
    for (const a of day.activities) {
      if (!catalog.get(a.placeId)) errors.push(`day ${day.day}: unknown placeId "${a.placeId}"`);
      else if (seen.has(a.placeId)) errors.push(`day ${day.day}: "${a.placeId}" is already used on another day or stop`);
      seen.add(a.placeId);
    }
  }
  if (errors.length) return { ok: false, errors };

  const days: TripDay[] = [];
  for (const day of sortedDays) {
    const activities: Activity[] = [];
    let transportCost = 0;
    let cursor = 0;
    let prevPlace: Place | null = null;

    const ordered = [...day.activities].sort((a, b) => toMinutes(a.startTime) - toMinutes(b.startTime));
    for (const a of ordered) {
      const place = catalog.get(a.placeId)!;
      let travelMinutes = 0;
      let travelMode: Activity['travelMode'] = null;
      let km: number | null = null;
      if (prevPlace) {
        const leg = estimateLeg(prevPlace, place, inputs.travelers, inputs.limitWalking);
        travelMinutes = leg.minutes;
        travelMode = leg.mode;
        km = leg.km;
        transportCost += leg.cost;
      }
      const proposed = toMinutes(a.startTime);
      const earliest = prevPlace ? cursor + travelMinutes : PLANNING.dayStart;
      const start = Math.max(proposed, earliest);
      const end = start + a.durationMinutes;
      if (end > PLANNING.dayEnd) {
        errors.push(`day ${day.day}: "${a.placeId}" would end at ${toHHMM(end)}, after ${toHHMM(PLANNING.dayEnd)}; use fewer or shorter stops`);
      }

      const perPerson = ticketPerPerson(place, inputs.visitorType);
      activities.push({
        placeId: a.placeId,
        startTime: toHHMM(start),
        durationMinutes: a.durationMinutes,
        note: a.note ?? null,
        travelMinutes,
        travelMode,
        distanceKm: km,
        estimatedCost: perPerson === null ? null : perPerson * inputs.travelers,
        currency: 'EGP',
        verificationStatus: place.ticket.status,
      });
      cursor = end;
      prevPlace = place;
    }
    days.push({ day: day.day, activities, transportCost });
  }
  if (errors.length) return { ok: false, errors };

  const costSummary = summarizeCosts(days, inputs);
  const placesUsed = [...seen].map((id) => catalog.get(id)!);

  return {
    ok: true,
    trip: {
      id: previous?.id ?? randomUUID(),
      version: (previous?.version ?? 0) + 1,
      destination: inputs.destination,
      durationDays: inputs.durationDays,
      startDate: inputs.startDate ?? null,
      travelers: inputs.travelers,
      visitorType: inputs.visitorType,
      budget: { amount: inputs.budget, currency: inputs.currency, scope: inputs.budgetScope },
      days,
      costSummary,
      assumptions: assumptionsFor(inputs, placesUsed, costSummary),
      sources: placesUsed.map((p) => ({ placeId: p.id, url: p.ticket.source })),
      places: placesUsed.map(placeRef),
    },
  };
}

export function summarizeCosts(days: TripDay[], inputs: TripInputs): CostSummary {
  const all = days.flatMap((d) => d.activities);
  const tickets = all.reduce((sum, a) => sum + (a.estimatedCost ?? 0), 0);
  const transport = days.reduce((sum, d) => sum + d.transportCost, 0);
  const knownTotal = tickets + transport;
  const unknownCostPlaceIds = all.filter((a) => a.estimatedCost === null).map((a) => a.placeId);

  const budgetForGroup =
    inputs.currency !== 'EGP'
      ? null
      : inputs.budgetScope === 'group'
        ? inputs.budget
        : inputs.budget * inputs.travelers;

  let fitsBudget: boolean | null;
  if (budgetForGroup === null) fitsBudget = null;
  else if (knownTotal > budgetForGroup) fitsBudget = false; // certain even with unknown costs
  else fitsBudget = unknownCostPlaceIds.length ? null : true;

  return {
    currency: 'EGP',
    tickets,
    transport,
    knownTotal,
    perPerson: Math.round(knownTotal / inputs.travelers),
    unknownCostPlaceIds,
    budgetForGroup,
    fitsBudget,
  };
}

/** What the app needs to show a place it may not have in its own list. */
export function placeRef(p: Place): PlaceRef {
  return { placeId: p.id, name: p.name, nameAr: p.nameAr, lat: p.lat, lng: p.lng, category: p.category, externalId: p.externalId, externalSource: p.externalSource };
}

function assumptionsFor(inputs: TripInputs, places: Place[], costs: CostSummary): string[] {
  const list = [
    `Ticket prices are adult ${inputs.visitorType === 'foreigner' ? 'foreigner' : 'Egyptian'} prices; student and child discounts are not applied.`,
    'Travel times and ride-hailing costs are estimates from straight-line distance, not road routes.',
    'Getting to the first stop of each day, meals, and accommodation are not included.',
  ];
  const unknownHours = places.filter((p) => p.openingHours.status === 'unknown').map((p) => p.name);
  if (unknownHours.length) list.push(`Opening hours are not confirmed for: ${unknownHours.join(', ')}.`);
  if (costs.unknownCostPlaceIds.length) {
    const names = costs.unknownCostPlaceIds.map((id) => places.find((p) => p.id === id)?.name ?? id);
    list.push(`Ticket prices are unknown for: ${names.join(', ')}; they are not in the total.`);
  }
  if (costs.budgetForGroup === null) {
    list.push(`Costs are in EGP and the budget is in ${inputs.currency}; no exchange rate is applied, so the budget was not checked.`);
  }
  return list;
}

/** Replaces only the days the model changed; every other day is kept as it was. */
export function mergeChangedDays(draft: TripPlan, changed: PlannedDay[]): PlannedDay[] {
  const replacements = new Map(changed.map((d) => [d.day, d]));
  return draft.days.map(
    (d) =>
      replacements.get(d.day) ?? {
        day: d.day,
        activities: d.activities.map((a) => ({
          placeId: a.placeId,
          startTime: a.startTime,
          durationMinutes: a.durationMinutes,
          note: a.note ?? null,
        })),
      },
  );
}

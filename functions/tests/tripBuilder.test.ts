import { describe, expect, it } from 'vitest';
import { tripPlanSchema, type PlannedDay } from '../src/schemas/trip.js';
import { getPlace } from '../src/services/tourismContext.js';
import { buildTrip, estimateLeg, mergeChangedDays, type TripInputs } from '../src/services/tripBuilder.js';

const inputs: TripInputs = {
  destination: 'cairo',
  durationDays: 2,
  travelers: 2,
  visitorType: 'foreigner',
  budget: 5000,
  currency: 'EGP',
  budgetScope: 'group',
};

const twoDays: PlannedDay[] = [
  {
    day: 1,
    activities: [
      { placeId: 'egyptian_museum', startTime: '09:00', durationMinutes: 180 },
      // Deliberately overlaps the museum: the builder must move it.
      { placeId: 'khan_el_khalili', startTime: '10:00', durationMinutes: 120 },
    ],
  },
  { day: 2, activities: [{ placeId: 'giza_pyramids', startTime: '09:00', durationMinutes: 240 }] },
];

const mins = (t: string) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3));

function build(days = twoDays, overrides: Partial<TripInputs> = {}) {
  const result = buildTrip(days, { ...inputs, ...overrides });
  if (!result.ok) throw new Error(result.errors.join('; '));
  return result.trip;
}

describe('buildTrip', () => {
  it('produces a trip that matches the published schema', () => {
    const trip = build();
    expect(tripPlanSchema.safeParse(trip).success).toBe(true);
    expect(trip.version).toBe(1);
  });

  it('reflows overlapping stops so travel time fits between them', () => {
    const [museum, khan] = build().days[0].activities;
    const museumEnd = mins(museum.startTime) + museum.durationMinutes;
    expect(khan.travelMode).toBe('car');
    expect(khan.travelMinutes).toBeGreaterThan(0);
    expect(mins(khan.startTime)).toBeGreaterThanOrEqual(museumEnd + khan.travelMinutes);
    expect(museum.travelMinutes).toBe(0);
  });

  it('prices tickets for the whole group from the dataset, in the server', () => {
    const trip = build();
    const [museum, khan] = trip.days[0].activities;
    expect(museum.estimatedCost).toBe(550 * 2);
    expect(museum.verificationStatus).toBe('verified');
    expect(khan.estimatedCost).toBe(0);
    expect(khan.verificationStatus).toBe('estimated');
    expect(trip.days[1].activities[0].estimatedCost).toBe(700 * 2);

    const c = trip.costSummary;
    expect(c.tickets).toBe(2500);
    expect(c.transport).toBe(trip.days[0].transportCost + trip.days[1].transportCost);
    expect(c.knownTotal).toBe(c.tickets + c.transport);
    expect(c.perPerson).toBe(Math.round(c.knownTotal / 2));
    expect(c.fitsBudget).toBe(true);
  });

  it('uses Egyptian prices for Egyptian visitors', () => {
    const trip = build(twoDays, { visitorType: 'egyptian' });
    expect(trip.costSummary.tickets).toBe((30 + 60) * 2);
  });

  it('keeps unknown prices as null and does not claim the budget fits', () => {
    const days: PlannedDay[] = [
      { day: 1, activities: [{ placeId: 'coptic_museum', startTime: '10:00', durationMinutes: 90 }] },
    ];
    const trip = build(days, { durationDays: 1 });
    expect(trip.days[0].activities[0].estimatedCost).toBeNull();
    expect(trip.costSummary.unknownCostPlaceIds).toEqual(['coptic_museum']);
    expect(trip.costSummary.fitsBudget).toBeNull();
    expect(trip.assumptions.join(' ')).toContain('The Coptic Museum');
  });

  it('reports over budget even when some costs are unknown', () => {
    const days: PlannedDay[] = [
      {
        day: 1,
        activities: [
          { placeId: 'giza_pyramids', startTime: '09:00', durationMinutes: 180 },
          { placeId: 'coptic_museum', startTime: '14:00', durationMinutes: 90 },
        ],
      },
    ];
    const trip = build(days, { durationDays: 1, budget: 500 });
    expect(trip.costSummary.fitsBudget).toBe(false);
  });

  it('multiplies a per-person budget by the number of travelers', () => {
    const trip = build(twoDays, { budget: 1000, budgetScope: 'per_person', travelers: 3 });
    expect(trip.costSummary.budgetForGroup).toBe(3000);
  });

  it('does not compare against a budget in another currency', () => {
    const trip = build(twoDays, { currency: 'USD', budget: 300 });
    expect(trip.costSummary.budgetForGroup).toBeNull();
    expect(trip.costSummary.fitsBudget).toBeNull();
    expect(trip.assumptions.join(' ')).toContain('no exchange rate');
  });

  it.each([
    ['a wrong number of days', [twoDays[0]], /numbered 1, 2/],
    [
      'an unknown place',
      [twoDays[0], { day: 2, activities: [{ placeId: 'eiffel_tower', startTime: '09:00', durationMinutes: 60 }] }],
      /unknown placeId "eiffel_tower"/,
    ],
    [
      'a place used twice',
      [twoDays[0], { day: 2, activities: [{ placeId: 'egyptian_museum', startTime: '09:00', durationMinutes: 60 }] }],
      /already used/,
    ],
    [
      'a day that runs past 22:00',
      [twoDays[0], { day: 2, activities: [{ placeId: 'giza_pyramids', startTime: '20:00', durationMinutes: 180 }] }],
      /after 22:00/,
    ],
  ])('rejects %s', (_label, days, message) => {
    const result = buildTrip(days as PlannedDay[], inputs);
    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.errors.join('; ')).toMatch(message);
  });

  it('keeps the id and bumps the version when rebuilding a draft', () => {
    const first = build();
    const second = buildTrip(twoDays, inputs, first);
    expect(second.ok && second.trip.id).toBe(first.id);
    expect(second.ok && second.trip.version).toBe(2);
  });
});

describe('travel estimates', () => {
  const khan = getPlace('khan_el_khalili')!;
  const park = getPlace('al_azhar_park')!;

  it('walks between places under a kilometre apart', () => {
    const leg = estimateLeg(khan, park, 2);
    expect(leg.mode).toBe('walk');
    expect(leg.cost).toBe(0);
  });

  it('rides instead of walking when the user asked to limit walking', () => {
    const leg = estimateLeg(khan, park, 2, true);
    expect(leg.mode).toBe('car');
    expect(leg.cost).toBeGreaterThan(0);
  });

  it('prices one car per four travelers', () => {
    const museum = getPlace('egyptian_museum')!;
    const one = estimateLeg(museum, khan, 4).cost;
    expect(estimateLeg(museum, khan, 5).cost).toBe(one * 2);
  });
});

describe('mergeChangedDays', () => {
  it('replaces only the changed day and keeps the others exactly', () => {
    const draft = build();
    const merged = mergeChangedDays(draft, [
      { day: 2, activities: [{ placeId: 'citadel_of_saladin', startTime: '10:00', durationMinutes: 120 }] },
    ]);
    expect(merged[1].activities[0].placeId).toBe('citadel_of_saladin');
    expect(merged[0].activities.map((a) => [a.placeId, a.startTime, a.durationMinutes])).toEqual(
      draft.days[0].activities.map((a) => [a.placeId, a.startTime, a.durationMinutes]),
    );
  });
});

import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { FakeProvider } from '../src/providers/fakeProvider.js';
import type { LlmResult } from '../src/providers/llmProvider.js';
import { tripPlanSchema, type TripPlan } from '../src/schemas/trip.js';
import { buildTrip } from '../src/services/tripBuilder.js';
import { body, COMPLETE_PREFS, json, setup } from './helpers.js';

const send = (app: ReturnType<typeof setup>['app'], payload: unknown) =>
  request(app).post('/v1/chat').set('Authorization', 'Bearer token-alice').send(payload as object);

/** A provider that plays back one scripted output per call. */
const scripted = (...outputs: LlmResult[]) => new FakeProvider((_req, call) => outputs[Math.min(call, outputs.length) - 1]);

const itinerary = {
  days: [
    {
      day: 1,
      activities: [
        { placeId: 'egyptian_museum', startTime: '09:00', durationMinutes: 180 },
        { placeId: 'khan_el_khalili', startTime: '13:00', durationMinutes: 120 },
      ],
    },
    { day: 2, activities: [{ placeId: 'giza_pyramids', startTime: '09:00', durationMinutes: 240 }] },
  ],
};

function draft(): TripPlan {
  const result = buildTrip(itinerary.days, { ...COMPLETE_PREFS });
  if (!result.ok) throw new Error(result.errors.join());
  return result.trip;
}

describe('preference collection', () => {
  it('asks for what is missing and returns the merged preferences', async () => {
    const provider = scripted(
      json({
        intent: 'plan_trip',
        reply: 'How many travelers, and what is your budget?',
        preferenceUpdates: { destination: 'cairo', durationDays: 3 },
        itinerary: null,
      }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ message: 'I want a three-day trip in Cairo' }));
    expect(res.status).toBe(200);
    expect(res.body.action).toBe('ask_preferences');
    expect(res.body.reply).toBe('How many travelers, and what is your budget?');
    expect(res.body.preferences).toEqual({ destination: 'cairo', durationDays: 3 });
    expect(res.body.missingFields).toEqual(['travelers', 'visitorType', 'budget', 'currency', 'budgetScope']);
    expect(res.body.tripDraft).toBeNull();
  });

  it('keeps earlier answers and applies a correction', async () => {
    const provider = scripted(
      json({ intent: 'plan_trip', reply: 'Noted.', preferenceUpdates: { durationDays: 2, travelers: 4 } }),
    );
    const { app } = setup({ provider });
    const res = await send(
      app,
      body({ context: { preferences: { destination: 'cairo', durationDays: 3, budget: 9000, currency: 'EGP' } } }),
    );
    expect(res.body.preferences).toEqual({
      destination: 'cairo',
      durationDays: 2,
      travelers: 4,
      budget: 9000,
      currency: 'EGP',
    });
  });

  it('ignores invalid values from the model without losing the earlier one', async () => {
    const provider = scripted(
      json({ reply: 'ok', preferenceUpdates: { travelers: 0, durationDays: 'two', currency: 'usd', isAdmin: true } }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: { travelers: 2, durationDays: 3 } } }));
    expect(res.body.preferences).toEqual({ travelers: 2, durationDays: 3, currency: 'USD' });
  });

  it('asks deterministically when the model plans without the required details', async () => {
    const provider = scripted(json({ intent: 'plan_trip', reply: 'Here is your plan!', itinerary }));
    const { app } = setup({ provider });
    const res = await send(app, body({ locale: 'ar', context: { preferences: { destination: 'cairo', durationDays: 2 } } }));
    expect(res.body.action).toBe('ask_preferences');
    expect(res.body.tripDraft).toBeNull();
    expect(res.body.reply).toContain('عدد المسافرين');
    expect(res.body.reply).toContain('للفرد ولا للمجموعة');
  });
});

describe('trip creation', () => {
  it('creates a validated, priced trip when every detail is known', async () => {
    const provider = scripted(json({ intent: 'plan_trip', reply: 'Here is your two-day plan.', itinerary }));
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: COMPLETE_PREFS } }));
    expect(res.status).toBe(200);
    expect(res.body.action).toBe('trip_created');
    expect(tripPlanSchema.safeParse(res.body.tripDraft).success).toBe(true);
    expect(res.body.tripDraft.costSummary.tickets).toBe(2500);
    expect(res.body.missingFields).toEqual([]);
    expect(res.body.sources.map((s: { placeId: string }) => s.placeId).sort()).toEqual([
      'egyptian_museum',
      'giza_pyramids',
      'khan_el_khalili',
    ]);
  });

  it('asks the model for JSON and tells it what is required', async () => {
    const provider = scripted(json({ reply: 'hi' }));
    const { app } = setup({ provider });
    await send(app, body());
    const call = provider.calls[0];
    expect(call.json).toBe(true);
    expect(call.system).toContain('destination, durationDays, travelers, visitorType, budget, currency, budgetScope');
    expect(call.system).toContain('Today is 2026-12-10');
  });

  it('accepts JSON wrapped in a code fence', async () => {
    const provider = scripted({ text: '```json\n{"intent":"answer","reply":"Fenced"}\n```' });
    const { app } = setup({ provider });
    const res = await send(app, body());
    expect(res.body.reply).toBe('Fenced');
  });

  it('repairs an invalid itinerary once, telling the model what was wrong', async () => {
    const bad = { days: [{ day: 1, activities: [{ placeId: 'eiffel_tower', startTime: '09:00', durationMinutes: 60 }] }] };
    const provider = scripted(
      json({ intent: 'plan_trip', reply: 'Plan', itinerary: bad }),
      json({ intent: 'plan_trip', reply: 'Fixed plan', itinerary }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: COMPLETE_PREFS } }));
    expect(res.body.action).toBe('trip_created');
    expect(res.body.reply).toBe('Fixed plan');
    expect(provider.calls).toHaveLength(2);
    expect(provider.calls[1].messages.at(-1)?.text).toMatch(/unknown placeId "eiffel_tower"/);
  });

  it('keeps the preferences from the first attempt when the repair omits them', async () => {
    const provider = scripted(
      // All required details given, but the model asks about pace instead of planning.
      json({ intent: 'plan_trip', reply: 'Which pace?', preferenceUpdates: COMPLETE_PREFS, itinerary: null }),
      json({ intent: 'plan_trip', reply: 'Here is your plan.', itinerary }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ message: 'Plan 2 days in Cairo for 2 foreigners, 4000 EGP per person' }));
    expect(res.body.action).toBe('trip_created');
    expect(res.body.reply).toBe('Here is your plan.');
    expect(res.body.preferences).toMatchObject(COMPLETE_PREFS);
    expect(provider.calls[1].messages.at(-1)?.text).toMatch(/must include "itinerary"/);
  });

  it('tells the model optional details must not block a plan', async () => {
    const provider = scripted(json({ reply: 'hi' }));
    const { app } = setup({ provider });
    await send(app, body());
    expect(provider.calls[0].system).toMatch(/MUST return\s+the full "itinerary" now/);
    expect(provider.calls[0].system).toContain('startDate, interests, pace and limitWalking are optional');
  });

  it('repairs malformed JSON', async () => {
    const provider = scripted({ text: 'Sure! Here you go' }, json({ reply: 'Recovered' }));
    const { app } = setup({ provider });
    const res = await send(app, body());
    expect(res.body.reply).toBe('Recovered');
  });

  it('gives up after one failed repair with a clear error, and allows a retry', async () => {
    const provider = scripted({ text: 'not json' });
    const { app } = setup({ provider });
    const payload = body();
    const res = await send(app, payload);
    expect(res.status).toBe(503);
    expect(res.body.error.code).toBe('model_invalid_output');
    expect(provider.calls).toHaveLength(2);
    expect((await send(app, payload)).status).toBe(503);
    expect(provider.calls).toHaveLength(4);
  });
});

describe('trip editing', () => {
  it('changes only the requested day, keeps the id and bumps the version', async () => {
    const current = draft();
    const provider = scripted(
      json({
        intent: 'edit_trip',
        reply: 'I swapped day 2 for the Citadel.',
        changedDays: [{ day: 2, activities: [{ placeId: 'citadel_of_saladin', startTime: '10:00', durationMinutes: 150 }] }],
        changeReason: 'You asked for less time in the sun.',
      }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: COMPLETE_PREFS, tripDraft: current } }));
    expect(res.status).toBe(200);
    expect(res.body.action).toBe('trip_updated');
    const updated: TripPlan = res.body.tripDraft;
    expect(updated.id).toBe(current.id);
    expect(updated.version).toBe(2);
    expect(updated.days[0]).toEqual(current.days[0]);
    expect(updated.days[1].activities[0].placeId).toBe('citadel_of_saladin');
    expect(res.body.tripChange).toEqual({ changedDays: [2], reason: 'You asked for less time in the sun.' });
  });

  it('recomputes costs instead of trusting the draft from the device', async () => {
    const tampered = draft();
    tampered.costSummary.knownTotal = 0;
    tampered.costSummary.fitsBudget = true;
    tampered.days[0].activities[0].estimatedCost = 0;
    const provider = scripted(
      json({
        intent: 'edit_trip',
        reply: 'Done.',
        changedDays: [{ day: 2, activities: [{ placeId: 'giza_pyramids', startTime: '08:30', durationMinutes: 240 }] }],
      }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: COMPLETE_PREFS, tripDraft: tampered } }));
    expect(res.body.tripDraft.days[0].activities[0].estimatedCost).toBe(1100);
    expect(res.body.tripDraft.costSummary.knownTotal).toBeGreaterThan(2500);
  });

  it('sends the current draft to the model in compact form', async () => {
    const provider = scripted(json({ reply: 'ok' }));
    const { app } = setup({ provider });
    await send(app, body({ context: { preferences: COMPLETE_PREFS, tripDraft: draft() } }));
    const system = provider.calls[0].system;
    expect(system).toMatch(/Current trip draft: \{"durationDays":2/);
    expect(system).not.toContain('costSummary');
  });

  it('rejects edits to days the trip does not have, then repairs', async () => {
    const provider = scripted(
      json({ intent: 'edit_trip', reply: 'x', changedDays: [{ day: 5, activities: itinerary.days[1].activities }] }),
      json({ intent: 'answer', reply: 'Your trip has two days; which one should change?' }),
    );
    const { app } = setup({ provider });
    const res = await send(app, body({ context: { preferences: COMPLETE_PREFS, tripDraft: draft() } }));
    expect(provider.calls[1].messages.at(-1)?.text).toMatch(/day 5, but the trip has 2 days/);
    expect(res.body.action).toBe('answer');
    expect(res.body.tripDraft.version).toBe(1);
  });

  it('rejects a draft that does not match the trip schema', async () => {
    const { app } = setup();
    const res = await send(app, body({ context: { tripDraft: { id: 'x', days: [] } } }));
    expect(res.status).toBe(422);
  });
});

describe('scope', () => {
  it('passes through out-of-scope replies', async () => {
    const provider = scripted(json({ intent: 'out_of_scope', reply: 'I can only help with trips in Cairo and Giza.' }));
    const { app } = setup({ provider });
    const res = await send(app, body({ message: 'Write me a poem about football' }));
    expect(res.body.action).toBe('out_of_scope');
    expect(res.body.tripDraft).toBeNull();
  });

  it('returns the model summary for the device to store', async () => {
    const provider = scripted(json({ reply: 'ok', summary: 'User plans 2 days in Cairo.' }));
    const { app } = setup({ provider });
    const res = await send(app, body());
    expect(res.body.summary).toBe('User plans 2 days in Cairo.');
  });
});

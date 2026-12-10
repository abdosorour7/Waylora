import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { FakeProvider } from '../src/providers/fakeProvider.js';
import type { ChatResponse } from '../src/schemas/chat.js';
import { chatRequestSchema } from '../src/schemas/chat.js';
import { handleChat } from '../src/services/chatService.js';
import { toPlace } from '../src/services/geoapifyPlaces.js';
import { COMPLETE_PREFS, json, NOW } from './helpers.js';

/**
 * Real server responses shared with the Flutter tests
 * (test/features/ai_chat/fixtures), so both sides test the same contract.
 * Regenerate with: UPDATE_FIXTURES=1 npm test
 */
const dir = new URL('../../test/features/ai_chat/fixtures/', import.meta.url);
const FIXED_TRIP_ID = '11111111-2222-4333-8444-555555555555';

const itinerary = {
  days: [
    {
      day: 1,
      activities: [
        { placeId: 'egyptian_museum', startTime: '09:00', durationMinutes: 180, note: 'Start early to avoid crowds.' },
        { placeId: 'khan_el_khalili', startTime: '13:00', durationMinutes: 120 },
        { placeId: 'al_azhar_park', startTime: '15:30', durationMinutes: 90 },
      ],
    },
    {
      day: 2,
      activities: [
        { placeId: 'giza_pyramids', startTime: '08:30', durationMinutes: 240 },
        { placeId: 'coptic_museum', startTime: '14:00', durationMinutes: 90 },
      ],
    },
  ],
};

/** A map-database place, as the server builds it from a Geoapify result. */
export const MAP_PLACE = toPlace(
  {
    place_id: '51f0ad4f3a1c4c3f40598c7a6a6e6c0c3e40f00103f9014d2b1c0a00000000',
    name: 'Bab Zuweila',
    lat: 30.04291,
    lon: 31.25787,
    categories: ['tourism.sights', 'heritage'],
    formatted: 'Bab Zuweila, Al Darb Al Ahmar, Cairo, Egypt',
    datasource: { raw: { 'name:en': 'Bab Zuweila', 'name:ar': 'باب زويلة' } },
  },
  'cairo',
)!;

async function respond(
  output: Record<string, unknown>,
  body: Record<string, unknown>,
  mapPlaces = [MAP_PLACE],
): Promise<ChatResponse> {
  const request = chatRequestSchema.parse({
    requestId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
    locale: 'en',
    message: 'fixture',
    ...body,
  });
  const response = await handleChat(request, new FakeProvider(() => json(output)), NOW, undefined, mapPlaces);
  if (response.tripDraft) response.tripDraft.id = FIXED_TRIP_ID;
  return response;
}

async function fixtures(): Promise<Record<string, ChatResponse>> {
  const askPreferences = await respond(
    {
      intent: 'plan_trip',
      reply: 'How many travelers, and is the budget per person or for the group?',
      preferenceUpdates: { destination: 'cairo', durationDays: 2 },
      summary: 'User wants 2 days in Cairo.',
    },
    { message: 'Plan 2 days in Cairo' },
  );
  const tripCreated = await respond(
    { intent: 'plan_trip', reply: 'Here is your two-day plan.', itinerary, summary: 'Two-day Cairo plan created.' },
    { context: { preferences: COMPLETE_PREFS } },
  );
  const tripUpdated = await respond(
    {
      intent: 'edit_trip',
      reply: 'I replaced the Coptic Museum with the Citadel.',
      changedDays: [
        {
          day: 2,
          activities: [
            { placeId: 'giza_pyramids', startTime: '08:30', durationMinutes: 240 },
            { placeId: 'citadel_of_saladin', startTime: '14:30', durationMinutes: 120 },
          ],
        },
      ],
      changeReason: 'You asked to swap the museum for a view.',
    },
    { context: { preferences: COMPLETE_PREFS, tripDraft: tripCreated.tripDraft } },
  );
  const tripWithMapPlace = await respond(
    {
      intent: 'plan_trip',
      reply: 'A day in Islamic Cairo. The Bab Zuweila ticket price is not confirmed.',
      itinerary: {
        days: [
          {
            day: 1,
            activities: [
              { placeId: 'khan_el_khalili', startTime: '10:00', durationMinutes: 120 },
              { placeId: MAP_PLACE.id, startTime: '12:30', durationMinutes: 60 },
            ],
          },
        ],
      },
      summary: 'One-day Islamic Cairo plan.',
    },
    { context: { preferences: { ...COMPLETE_PREFS, durationDays: 1 } } },
  );
  return {
    'chat_ask_preferences.json': askPreferences,
    'chat_trip_with_map_place.json': tripWithMapPlace,
    'chat_trip_created.json': tripCreated,
    'chat_trip_updated.json': tripUpdated,
  };
}

describe('contract fixtures for the Flutter app', () => {
  it('match what the server produces', async () => {
    const current = await fixtures();
    if (process.env.UPDATE_FIXTURES) {
      if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
      for (const [name, value] of Object.entries(current)) {
        writeFileSync(new URL(name, dir), `${JSON.stringify(value, null, 2)}\n`);
      }
    }
    for (const [name, value] of Object.entries(current)) {
      const saved = JSON.parse(readFileSync(new URL(name, dir), 'utf8'));
      expect(saved, `${name} is stale: run UPDATE_FIXTURES=1 npm test`).toEqual(JSON.parse(JSON.stringify(value)));
    }
  });
});

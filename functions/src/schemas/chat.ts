import { z } from 'zod';
import { tripPlanSchema, type TripPlan } from './trip.js';

export const LIMITS = {
  messageChars: 2_000,
  recentMessages: 12,
  summaryChars: 1_000,
  tripDraftChars: 40_000,
} as const;

/** One schema per field so a single bad value from the model can be dropped on its own. */
export const preferenceFields = {
  /** Lower-case English name of a city in Egypt, e.g. "luxor"; the server folds spellings. */
  destination: z.string().trim().min(2).max(40).regex(/^[a-z][a-z '-]*$/),
  durationDays: z.int().min(1).max(14),
  startDate: z.iso.date(),
  travelers: z.int().min(1).max(20),
  visitorType: z.enum(['foreigner', 'egyptian']),
  budget: z.number().positive().max(10_000_000),
  currency: z.string().regex(/^[A-Z]{3}$/),
  budgetScope: z.enum(['per_person', 'group']),
  interests: z.array(z.string().trim().min(1).max(40)).max(10),
  pace: z.enum(['relaxed', 'moderate', 'packed']),
  limitWalking: z.boolean(),
} as const;

export const tripPreferencesSchema = z.object(preferenceFields).partial().strict();

export type TripPreferences = z.infer<typeof tripPreferencesSchema>;
export type PreferenceField = keyof typeof preferenceFields;

/** Needed before an itinerary can be priced honestly. */
export const REQUIRED_FOR_TRIP = [
  'destination',
  'durationDays',
  'travelers',
  'visitorType',
  'budget',
  'currency',
  'budgetScope',
] as const satisfies readonly PreferenceField[];

const chatTurnSchema = z.object({
  role: z.enum(['user', 'assistant']),
  text: z.string().trim().min(1).max(LIMITS.messageChars),
});

export const chatRequestSchema = z
  .object({
    requestId: z.uuid(),
    locale: z.enum(['ar', 'en']),
    message: z.string().trim().min(1).max(LIMITS.messageChars),
    context: z
      .object({
        summary: z.string().trim().max(LIMITS.summaryChars).nullable().default(null),
        recentMessages: z.array(chatTurnSchema).max(LIMITS.recentMessages).default([]),
        preferences: tripPreferencesSchema.default({}),
        tripDraft: z
          .unknown()
          .refine((v) => v == null || JSON.stringify(v).length <= LIMITS.tripDraftChars, {
            message: `tripDraft exceeds ${LIMITS.tripDraftChars} characters`,
          })
          .pipe(tripPlanSchema.nullable())
          .nullable()
          .default(null),
      })
      .strict()
      .default({ summary: null, recentMessages: [], preferences: {}, tripDraft: null }),
  })
  .strict();

export type ChatRequest = z.infer<typeof chatRequestSchema>;

export type ChatAction = 'answer' | 'ask_preferences' | 'trip_created' | 'trip_updated' | 'out_of_scope';

export interface SourceRef {
  placeId: string;
  url: string | null;
}

export interface TripChange {
  changedDays: number[];
  reason: string | null;
}

export interface ChatResponse {
  requestId: string;
  reply: string;
  action: ChatAction;
  missingFields: PreferenceField[];
  preferences: TripPreferences;
  summary: string | null;
  tripDraft: TripPlan | null;
  tripChange: TripChange | null;
  sources: SourceRef[];
}

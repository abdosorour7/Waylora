import { z } from 'zod';

export const LIMITS = {
  messageChars: 2_000,
  recentMessages: 12,
  summaryChars: 2_000,
  tripDraftChars: 20_000,
} as const;

export const tripPreferencesSchema = z
  .object({
    destination: z.enum(['cairo', 'giza']),
    durationDays: z.int().min(1).max(14),
    startDate: z.iso.date(),
    travelers: z.int().min(1).max(20),
    budget: z.number().positive().max(10_000_000),
    currency: z.string().regex(/^[A-Z]{3}$/),
    budgetScope: z.enum(['per_person', 'group']),
    interests: z.array(z.string().trim().min(1).max(40)).max(10),
    pace: z.enum(['relaxed', 'moderate', 'packed']),
  })
  .partial()
  .strict();

export type TripPreferences = z.infer<typeof tripPreferencesSchema>;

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
        // Trip drafts get a full schema in Week 3; until then only size is bounded.
        tripDraft: z
          .unknown()
          .refine((v) => v === undefined || v === null || JSON.stringify(v).length <= LIMITS.tripDraftChars, {
            message: `tripDraft exceeds ${LIMITS.tripDraftChars} characters`,
          })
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

export interface ChatResponse {
  requestId: string;
  reply: string;
  action: ChatAction;
  missingFields: string[];
  preferences: TripPreferences;
  summary: string | null;
  tripDraft: unknown;
  sources: SourceRef[];
}

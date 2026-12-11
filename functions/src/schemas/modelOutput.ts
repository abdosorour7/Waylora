import { z } from 'zod';
import { plannedDaySchema } from './trip.js';

/**
 * The JSON contract the model must follow. Preference updates are left loose
 * here and validated field by field, so one bad value doesn't discard the turn.
 */
export const modelOutputSchema = z.object({
  intent: z.enum(['answer', 'plan_trip', 'edit_trip', 'out_of_scope']),
  reply: z.string().trim().min(1).max(4_000),
  preferenceUpdates: z.record(z.string(), z.unknown()).nullish().transform((v) => v ?? {}),
  summary: z.string().trim().max(1_000).nullish().transform((v) => v ?? null),
  itinerary: z
    .object({ days: z.array(plannedDaySchema).min(1).max(14) })
    .nullish()
    .transform((v) => v ?? null),
  changedDays: z.array(plannedDaySchema).min(1).max(14).nullish().transform((v) => v ?? null),
  changeReason: z.string().trim().max(500).nullish().transform((v) => v ?? null),
});

export type ModelOutput = z.infer<typeof modelOutputSchema>;

/** Accepts plain JSON or JSON wrapped in a ```json fence. */
export function extractJson(text: string): unknown {
  const fenced = /```(?:json)?\s*([\s\S]*?)```/i.exec(text);
  const candidate = (fenced ? fenced[1] : text).trim();
  return JSON.parse(candidate);
}

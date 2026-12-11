import { z } from 'zod';

export const hhmm = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'time must be HH:MM (24h)');
export const verificationStatus = z.enum(['verified', 'estimated', 'unknown']);

/** What the model proposes for one stop: the server fills in travel, costs and statuses. */
export const plannedActivitySchema = z.object({
  placeId: z.string().regex(/^[a-z0-9_]+$/),
  startTime: hhmm,
  durationMinutes: z.int().min(15).max(480),
  note: z.string().trim().max(200).nullish(),
});

export const plannedDaySchema = z.object({
  day: z.int().min(1).max(14),
  activities: z.array(plannedActivitySchema).min(1).max(5),
});

export type PlannedActivity = z.infer<typeof plannedActivitySchema>;
export type PlannedDay = z.infer<typeof plannedDaySchema>;

export const activitySchema = plannedActivitySchema.extend({
  /** Minutes from the previous stop; 0 for the first stop of a day. */
  travelMinutes: z.int().min(0),
  travelMode: z.enum(['walk', 'car']).nullable(),
  /** Straight-line distance from the previous stop; an estimate, not a road distance. */
  distanceKm: z.number().min(0).nullable(),
  /** Tickets for the whole group; null when the price is unknown. */
  estimatedCost: z.number().min(0).nullable(),
  currency: z.literal('EGP'),
  verificationStatus,
});

export const tripDaySchema = z.object({
  day: z.int().min(1).max(14),
  activities: z.array(activitySchema).min(1).max(5),
  /** Estimated ride-hailing cost for the day's car legs, whole group. */
  transportCost: z.number().min(0),
});

export const costSummarySchema = z.object({
  currency: z.literal('EGP'),
  tickets: z.number().min(0),
  transport: z.number().min(0),
  knownTotal: z.number().min(0),
  perPerson: z.number().min(0),
  unknownCostPlaceIds: z.array(z.string()),
  /** Budget converted to a group total; null when it is not in EGP. */
  budgetForGroup: z.number().nullable(),
  /** null when unknown costs or a non-EGP budget make the answer uncertain. */
  fitsBudget: z.boolean().nullable(),
});

/** Display data for every place in a trip, so the app can show map-database places too. */
export const placeRefSchema = z.object({
  placeId: z.string().regex(/^[a-z0-9_]+$/),
  name: z.string().trim().min(1).max(80),
  nameAr: z.string().trim().min(1).max(80),
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
  category: z.string().max(40),
  /** Map-database id (OpenTripMap xid or Geoapify place_id); null for curated places. */
  externalId: z.string().max(300).nullable(),
  externalSource: z.enum(['opentripmap', 'geoapify']).nullable(),
});

export const tripPlanSchema = z.object({
  id: z.uuid(),
  version: z.int().min(1),
  destination: z.string().trim().min(2).max(40).regex(/^[a-z][a-z '-]*$/),
  durationDays: z.int().min(1).max(14),
  startDate: z.iso.date().nullable(),
  travelers: z.int().min(1).max(20),
  visitorType: z.enum(['foreigner', 'egyptian']),
  budget: z.object({
    amount: z.number().positive(),
    currency: z.string().regex(/^[A-Z]{3}$/),
    scope: z.enum(['per_person', 'group']),
  }),
  days: z.array(tripDaySchema).min(1).max(14),
  costSummary: costSummarySchema,
  assumptions: z.array(z.string()),
  sources: z.array(z.object({ placeId: z.string(), url: z.string().nullable() })),
  /** Older drafts saved before this field have none. */
  places: z.array(placeRefSchema).max(70).default([]),
});

export type PlaceRef = z.infer<typeof placeRefSchema>;
export type Activity = z.infer<typeof activitySchema>;
export type TripDay = z.infer<typeof tripDaySchema>;
export type CostSummary = z.infer<typeof costSummarySchema>;
export type TripPlan = z.infer<typeof tripPlanSchema>;

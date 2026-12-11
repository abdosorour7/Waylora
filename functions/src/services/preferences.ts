import { cityKey } from './mapPlaces.js';
import {
  REQUIRED_FOR_TRIP,
  preferenceFields,
  type PreferenceField,
  type TripPreferences,
} from '../schemas/chat.js';

export interface MergeResult {
  preferences: TripPreferences;
  /** Fields the model sent with values that failed validation (kept from before). */
  rejected: string[];
}

/**
 * Applies the model's updates on top of what the app already knows. A later
 * value replaces an earlier one (the user corrected it); `null` clears a field;
 * invalid or unknown fields are ignored so earlier answers are never lost.
 */
export function mergePreferences(base: TripPreferences, updates: Record<string, unknown>): MergeResult {
  const preferences: Record<string, unknown> = { ...base };
  const rejected: string[] = [];

  for (const [key, raw] of Object.entries(updates)) {
    if (!(key in preferenceFields)) {
      rejected.push(key);
      continue;
    }
    if (raw === null) {
      delete preferences[key];
      continue;
    }
    const value =
      typeof raw !== 'string' ? raw : key === 'currency' ? raw.trim().toUpperCase() : key === 'destination' ? cityKey(raw) : raw;
    const parsed = preferenceFields[key as PreferenceField].safeParse(value);
    if (parsed.success) preferences[key] = parsed.data;
    else rejected.push(key);
  }
  return { preferences: preferences as TripPreferences, rejected };
}

export function missingForTrip(preferences: TripPreferences): PreferenceField[] {
  return REQUIRED_FOR_TRIP.filter((field) => preferences[field] === undefined);
}

const QUESTIONS: Record<(typeof REQUIRED_FOR_TRIP)[number], { en: string; ar: string }> = {
  destination: { en: 'which city in Egypt', ar: 'المدينة اللي عايز تزورها في مصر' },
  durationDays: { en: 'how many days', ar: 'عدد الأيام' },
  travelers: { en: 'how many travelers', ar: 'عدد المسافرين' },
  visitorType: {
    en: 'whether you are visiting as foreigners or Egyptians (ticket prices differ)',
    ar: 'هل أنتم أجانب ولا مصريين (أسعار التذاكر مختلفة)',
  },
  budget: { en: 'your budget', ar: 'الميزانية' },
  currency: { en: 'the budget currency', ar: 'عملة الميزانية' },
  budgetScope: { en: 'whether the budget is per person or for the whole group', ar: 'الميزانية للفرد ولا للمجموعة كلها' },
};

/** Deterministic fallback question when the model skipped asking. */
export function questionFor(missing: PreferenceField[], locale: 'ar' | 'en'): string {
  const parts = missing
    .filter((f): f is (typeof REQUIRED_FOR_TRIP)[number] => f in QUESTIONS)
    .map((f) => QUESTIONS[f][locale]);
  if (locale === 'ar') return `قبل ما أعمل الجدول، محتاج أعرف: ${parts.join('، ')}.`;
  return `Before I build the plan, I need to know: ${parts.join('; ')}.`;
}

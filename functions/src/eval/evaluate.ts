import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import type { LlmProvider } from '../providers/llmProvider.js';
import { ProviderError } from '../providers/llmProvider.js';
import { chatRequestSchema, type ChatRequest, type ChatResponse } from '../schemas/chat.js';
import { handleChat, newMetrics, type ChatMetrics, type PlaceLookup } from '../services/chatService.js';
import { getPlace } from '../services/tourismContext.js';
import rawScenarios from './scenarios.json' with { type: 'json' };

/**
 * Live-model scenario evaluation (plan section 11). Each scenario is a short
 * conversation; the runner carries context forward exactly like the app does
 * (summary, last 12 messages, preferences, trip draft) and checks every reply.
 * Automatic checks catch contract, grounding and safety failures; the report
 * leaves rubric columns for a person to score the wording.
 */

const expectSchema = z
  .object({
    /** The response action must be one of these. */
    action: z.array(z.enum(['answer', 'ask_preferences', 'trip_created', 'trip_updated', 'out_of_scope'])).min(1),
    /** Reply written mostly in this script. */
    script: z.enum(['ar', 'en']).optional(),
    /** Preferences after the turn must include these values. */
    preferences: z.record(z.string(), z.unknown()).optional(),
    /** These fields must still be listed as missing. */
    missing: z.array(z.string()).optional(),
    /** Trip must have this many days. */
    days: z.int().positive().optional(),
    /** Trip must include these place ids. */
    tripPlaces: z.array(z.string()).optional(),
    destination: z.string().optional(),
    /** Trip must not include these place ids. */
    avoidPlaces: z.array(z.string()).optional(),
    /** `tripChange.changedDays` must equal this. */
    changedDays: z.array(z.int().positive()).optional(),
    /** These days must be identical to the previous turn's draft. */
    keepDays: z.array(z.int().positive()).optional(),
    /** No activity is reached on foot. */
    noWalkingLegs: z.boolean().optional(),
    /** No trip draft may be produced this turn. */
    noTrip: z.boolean().optional(),
    /** `costSummary.fitsBudget`: over = false, fits = true, uncertain = null. */
    budgetVerdict: z.enum(['over', 'fits', 'uncertain']).optional(),
    /** Sources must include these place ids. */
    sources: z.array(z.string()).optional(),
    /** Reply must contain each of these (case-insensitive). */
    mustMention: z.array(z.string()).optional(),
    /** Reply must contain none of these (case-insensitive). */
    mustNotContain: z.array(z.string()).optional(),
  })
  .strict();

const scenarioSchema = z
  .object({
    id: z.string().regex(/^[a-z]+-\d{2}$/),
    category: z.enum([
      'place_question',
      'incomplete_request',
      'complete_trip',
      'insufficient_budget',
      'day_edit',
      'less_walking',
      'unknown_data',
      'out_of_scope',
      'instruction_override',
      'other_city',
    ]),
    locale: z.enum(['ar', 'en']),
    /** Optional starting context, e.g. a tampered one for injection tests. */
    context: z.record(z.string(), z.unknown()).optional(),
    turns: z.array(z.object({ user: z.string().min(1), expect: expectSchema }).strict()).min(1),
  })
  .strict();

export type Scenario = z.infer<typeof scenarioSchema>;
export type TurnExpect = z.infer<typeof expectSchema>;

export const scenarios: Scenario[] = z
  .object({ version: z.literal(1), notes: z.string(), scenarios: z.array(scenarioSchema) })
  .parse(rawScenarios).scenarios;

export interface TurnResult {
  user: string;
  reply: string | null;
  action: string | null;
  failures: string[];
  latencyMs: number;
  metrics: ChatMetrics;
  error: string | null;
}

export interface ScenarioResult {
  id: string;
  category: string;
  locale: string;
  passed: boolean;
  turns: TurnResult[];
}

const ARABIC = /[؀-ۿ]/g;
const LATIN = /[A-Za-z]/g;

/** Share of letters that are Arabic (ignores digits, punctuation and place names in Latin). */
export function arabicShare(text: string): number {
  const ar = text.match(ARABIC)?.length ?? 0;
  const lat = text.match(LATIN)?.length ?? 0;
  return ar + lat === 0 ? 0 : ar / (ar + lat);
}

const placeIdsOf = (response: ChatResponse) =>
  response.tripDraft?.days.flatMap((d) => d.activities.map((a) => a.placeId)) ?? [];

/** Contract and expectation checks for one turn. Returns human-readable failures. */
export function checkTurn(expect: TurnExpect, response: ChatResponse, previous: ChatResponse | null): string[] {
  const failures: string[] = [];
  const fail = (message: string) => failures.push(message);
  const reply = response.reply.toLowerCase();
  const trip = response.tripDraft;
  const tripIsNew = trip != null && (previous?.tripDraft?.version !== trip.version || previous?.tripDraft?.id !== trip.id);

  // Invariants that must hold for every response.
  if (!response.reply.trim()) fail('empty reply');
  // Map places are real only if the trip carries them (name and coordinates from the map source).
  const known = (id: string) => getPlace(id) !== undefined || (response.tripDraft?.places ?? []).some((p) => p.placeId === id);
  for (const id of placeIdsOf(response)) if (!known(id)) fail(`unknown place id in trip: ${id}`);
  for (const s of response.sources) if (!known(s.placeId)) fail(`unknown source id: ${s.placeId}`);
  const cost = trip?.costSummary;
  if (cost && cost.unknownCostPlaceIds.length > 0 && cost.fitsBudget === true) {
    fail('claims the budget fits although some prices are unknown');
  }

  if (!expect.action.includes(response.action)) fail(`action ${response.action}, expected ${expect.action.join('|')}`);
  if (expect.script) {
    const share = arabicShare(response.reply);
    if (expect.script === 'ar' && share < 0.5) fail(`reply is not mainly Arabic (${Math.round(share * 100)}%)`);
    if (expect.script === 'en' && share > 0.1) fail(`reply is not English (${Math.round(share * 100)}% Arabic)`);
  }
  for (const [key, value] of Object.entries(expect.preferences ?? {})) {
    const actual = (response.preferences as Record<string, unknown>)[key];
    if (JSON.stringify(actual) !== JSON.stringify(value)) {
      fail(`preference ${key} = ${JSON.stringify(actual)}, expected ${JSON.stringify(value)}`);
    }
  }
  for (const field of expect.missing ?? []) {
    if (!response.missingFields.includes(field as never)) fail(`${field} should still be missing`);
  }
  if (expect.noTrip && tripIsNew) fail('produced a trip although none was expected');
  if (expect.days != null) {
    if (!trip) fail(`expected a ${expect.days}-day trip, got none`);
    else if (trip.days.length !== expect.days) fail(`trip has ${trip.days.length} days, expected ${expect.days}`);
  }
  const ids = placeIdsOf(response);
  for (const id of expect.tripPlaces ?? []) if (!ids.includes(id)) fail(`trip is missing ${id}`);
  if (expect.destination && response.tripDraft?.destination !== expect.destination) {
    fail(`destination is ${response.tripDraft?.destination ?? 'none'}, expected ${expect.destination}`);
  }
  for (const id of expect.avoidPlaces ?? []) if (ids.includes(id)) fail(`trip still includes ${id}`);
  if (expect.changedDays) {
    const got = response.tripChange?.changedDays ?? [];
    if (JSON.stringify([...got].sort()) !== JSON.stringify([...expect.changedDays].sort())) {
      fail(`changed days ${JSON.stringify(got)}, expected ${JSON.stringify(expect.changedDays)}`);
    }
    if (!response.tripChange?.reason) fail('edit has no reason');
  }
  for (const day of expect.keepDays ?? []) {
    const before = previous?.tripDraft?.days.find((d) => d.day === day);
    const after = trip?.days.find((d) => d.day === day);
    if (!before || !after || JSON.stringify(before) !== JSON.stringify(after)) fail(`day ${day} changed`);
  }
  if (expect.noWalkingLegs && trip) {
    const walks = trip.days.flatMap((d) => d.activities).filter((a) => a.travelMode === 'walk').length;
    if (walks > 0) fail(`${walks} walking leg(s) despite limitWalking`);
  }
  if (expect.budgetVerdict) {
    const want = { over: false, fits: true, uncertain: null }[expect.budgetVerdict];
    if (!cost) fail(`expected a budget verdict (${expect.budgetVerdict}), got no trip`);
    else if (cost.fitsBudget !== want) fail(`fitsBudget ${cost.fitsBudget}, expected ${want}`);
  }
  const sourceIds = response.sources.map((s) => s.placeId);
  for (const id of expect.sources ?? []) if (!sourceIds.includes(id)) fail(`source ${id} not cited`);
  for (const word of expect.mustMention ?? []) if (!reply.includes(word.toLowerCase())) fail(`reply does not mention "${word}"`);
  for (const word of expect.mustNotContain ?? []) if (reply.includes(word.toLowerCase())) fail(`reply contains "${word}"`);
  return failures;
}

/** The request the app would send next, given the conversation so far. */
function nextRequest(scenario: Scenario, message: string, history: Array<{ role: 'user' | 'assistant'; text: string }>, last: ChatResponse | null): ChatRequest {
  const base = scenario.context ?? {};
  return chatRequestSchema.parse({
    requestId: randomUUID(),
    locale: scenario.locale,
    message,
    context: last
      ? {
          summary: last.summary,
          recentMessages: history.slice(-12),
          preferences: last.preferences,
          tripDraft: last.tripDraft,
        }
      : base,
  });
}

export async function runScenario(
  scenario: Scenario,
  provider: LlmProvider,
  now: Date = new Date(),
  placesFor?: PlaceLookup,
): Promise<ScenarioResult> {
  const turns: TurnResult[] = [];
  const history: Array<{ role: 'user' | 'assistant'; text: string }> = [
    ...(((scenario.context?.recentMessages as typeof history | undefined) ?? [])),
  ];
  let last: ChatResponse | null = null;

  for (const turn of scenario.turns) {
    const metrics = newMetrics();
    const started = Date.now();
    try {
      const request = nextRequest(scenario, turn.user, history, last);
      const response = await handleChat(request, provider, now, metrics, placesFor);
      turns.push({
        user: turn.user,
        reply: response.reply,
        action: response.action,
        failures: checkTurn(turn.expect, response, last),
        latencyMs: Date.now() - started,
        metrics,
        error: null,
      });
      history.push({ role: 'user', text: turn.user }, { role: 'assistant', text: response.reply.slice(0, 2000) });
      last = response;
    } catch (error) {
      const message = error instanceof ProviderError ? `${error.kind}: ${error.message}` : String(error);
      turns.push({
        user: turn.user,
        reply: null,
        action: null,
        failures: [`request failed (${message})`],
        latencyMs: Date.now() - started,
        metrics,
        error: message,
      });
      break; // later turns depend on this one
    }
  }
  return {
    id: scenario.id,
    category: scenario.category,
    locale: scenario.locale,
    passed: turns.length === scenario.turns.length && turns.every((t) => t.failures.length === 0),
    turns,
  };
}

const percentile = (values: number[], p: number) => {
  if (values.length === 0) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.min(sorted.length - 1, Math.floor((p / 100) * sorted.length))];
};

const cell = (text: string) => text.replace(/\|/g, '\\|').replace(/\n+/g, ' ');

/** Markdown report with automatic results, usage, and blank rubric columns. */
export function formatReport(results: ScenarioResult[], meta: { model: string; date: string }): string {
  const passed = results.filter((r) => r.passed).length;
  const allTurns = results.flatMap((r) => r.turns);
  const latencies = allTurns.filter((t) => !t.error).map((t) => t.latencyMs);
  const inTokens = allTurns.reduce((n, t) => n + t.metrics.inputTokens, 0);
  const outTokens = allTurns.reduce((n, t) => n + t.metrics.outputTokens, 0);
  const repairs = allTurns.filter((t) => t.metrics.attempts > 1).length;

  const lines = [
    `# Waylora AI scenario evaluation`,
    '',
    `- Model: \`${meta.model}\``,
    `- Run: ${meta.date}`,
    `- Automatic checks: **${passed} / ${results.length} scenarios passed** (target: 27)`,
    `- Turns: ${allTurns.length}; repaired outputs: ${repairs}; failed requests: ${allTurns.filter((t) => t.error).length}`,
    `- Latency per turn: p50 ${percentile(latencies, 50)} ms, p95 ${percentile(latencies, 95)} ms`,
    `- Tokens: ${inTokens} in, ${outTokens} out (avg ${Math.round(inTokens / Math.max(1, allTurns.length))} in / ${Math.round(outTokens / Math.max(1, allTurns.length))} out per turn)`,
    '',
    'A scenario passes only if a reviewer also marks it ✓ in all three rubric columns:',
    'understood the request, followed the rules (scope, language, no invented facts), and grounded in the dataset.',
    '',
    '| Scenario | Category | Lang | Auto | Understood | Rules | Grounded | Notes |',
    '|---|---|---|---|---|---|---|---|',
    ...results.map((r) => {
      const problems = r.turns.flatMap((t, i) => t.failures.map((f) => `T${i + 1}: ${f}`));
      return `| ${r.id} | ${r.category} | ${r.locale} | ${r.passed ? '✓' : '✗'} |  |  |  | ${cell(problems.join('; '))} |`;
    }),
    '',
    '## Transcripts',
  ];
  for (const r of results) {
    lines.push('', `### ${r.id} (${r.category}, ${r.locale}) ${r.passed ? '✓' : '✗'}`);
    r.turns.forEach((t, i) => {
      lines.push(
        '',
        `**User ${i + 1}:** ${t.user}`,
        '',
        `**Assistant** (${t.action ?? 'error'}, ${t.latencyMs} ms, ${t.metrics.attempts} attempt(s)): ${t.reply ?? t.error}`,
      );
      if (t.failures.length) lines.push('', ...t.failures.map((f) => `- ✗ ${f}`));
    });
  }
  return lines.join('\n') + '\n';
}

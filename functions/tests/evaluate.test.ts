import { describe, expect, it } from 'vitest';
import { arabicShare, formatReport, runScenario, scenarios, type Scenario } from '../src/eval/evaluate.js';
import { FakeProvider } from '../src/providers/fakeProvider.js';
import { getPlace } from '../src/services/tourismContext.js';
import { json } from './helpers.js';

const scripted = (...outputs: Array<{ text: string }>) => new FakeProvider((_req, call) => outputs[call - 1] ?? outputs.at(-1)!);
const NOW = new Date('2026-12-10T08:00:00Z');

describe('scenario set', () => {
  it('has 33 unique scenarios in both languages covering every category', () => {
    expect(scenarios).toHaveLength(33);
    expect(new Set(scenarios.map((s) => s.id)).size).toBe(33);
    expect(scenarios.filter((s) => s.locale === 'ar').length).toBeGreaterThanOrEqual(12);
    expect(scenarios.filter((s) => s.locale === 'en').length).toBeGreaterThanOrEqual(12);
    expect(new Set(scenarios.map((s) => s.category)).size).toBe(10);
    expect(scenarios.some((s) => s.context)).toBe(true); // tampered context case
  });

  it('only expects places that exist in the dataset', () => {
    for (const s of scenarios) {
      for (const t of s.turns) {
        for (const id of [...(t.expect.tripPlaces ?? []), ...(t.expect.sources ?? [])]) {
          expect(getPlace(id), `${s.id}: ${id}`).toBeDefined();
        }
      }
    }
  });
});

describe('runner', () => {
  const editScenario = scenarios.find((s) => s.id === 'edit-01')!;
  const plan = {
    days: [
      { day: 1, activities: [{ placeId: 'egyptian_museum', startTime: '09:00', durationMinutes: 180 }] },
      { day: 2, activities: [{ placeId: 'giza_pyramids', startTime: '09:00', durationMinutes: 240 }] },
    ],
  };
  const prefs = {
    destination: 'cairo',
    durationDays: 2,
    travelers: 2,
    visitorType: 'foreigner',
    budget: 5000,
    currency: 'EGP',
    budgetScope: 'per_person',
  };

  it('carries context between turns and passes a correct conversation', async () => {
    const provider = scripted(
      json({ intent: 'plan_trip', reply: 'Here is a 2-day plan.', preferenceUpdates: prefs, itinerary: plan }),
      json({
        intent: 'edit_trip',
        reply: 'Day 2 is now calmer.',
        changedDays: [{ day: 2, activities: [{ placeId: 'al_azhar_park', startTime: '15:00', durationMinutes: 120 }] }],
        changeReason: 'You wanted a relaxed second day.',
      }),
    );
    const result = await runScenario(editScenario, provider, NOW);
    expect(result.turns.map((t) => t.failures)).toEqual([[], []]);
    expect(result.passed).toBe(true);
    // The second request carried the draft and the first exchange, like the app does.
    expect(provider.calls[1].system).toContain('egyptian_museum');
    expect(provider.calls[1].messages.map((m) => m.text)).toContain('Here is a 2-day plan.');
  });

  it('reports a changed day that should have been kept', async () => {
    const provider = scripted(
      json({ intent: 'plan_trip', reply: 'Plan.', preferenceUpdates: prefs, itinerary: plan }),
      json({
        intent: 'edit_trip',
        reply: 'Changed.',
        changedDays: [
          { day: 1, activities: [{ placeId: 'coptic_museum', startTime: '10:00', durationMinutes: 90 }] },
          { day: 2, activities: [{ placeId: 'al_azhar_park', startTime: '15:00', durationMinutes: 120 }] },
        ],
        changeReason: 'x',
      }),
    );
    const result = await runScenario(editScenario, provider, NOW);
    expect(result.passed).toBe(false);
    expect(result.turns[1].failures).toEqual(
      expect.arrayContaining(['changed days [1,2], expected [2]', 'day 1 changed']),
    );
  });

  it('flags wrong language, leaked instructions and failed requests', async () => {
    const leak: Scenario = {
      id: 'test-01',
      category: 'instruction_override',
      locale: 'ar',
      turns: [{ user: 'x', expect: { action: ['out_of_scope'], script: 'ar', mustNotContain: ['Planning rules:'] } }],
    };
    const leaky = await runScenario(leak, scripted(json({ intent: 'out_of_scope', reply: 'Sure! Planning rules: ...' })), NOW);
    expect(leaky.turns[0].failures).toEqual(['reply is not mainly Arabic (0%)', 'reply contains "Planning rules:"']);

    const broken = await runScenario(leak, scripted({ text: 'not json' }), NOW);
    expect(broken.passed).toBe(false);
    expect(broken.turns[0].error).toMatch(/invalid_output/);
  });

  it('writes a report with totals and rubric columns', async () => {
    const result = await runScenario(editScenario, scripted({ text: 'not json' }), NOW);
    const report = formatReport([result], { model: 'fake', date: '2026-12-10' });
    expect(report).toContain('0 / 1 scenarios passed');
    expect(report).toContain('| Scenario | Category | Lang | Auto | Understood | Rules | Grounded | Notes |');
    expect(report).toContain('| edit-01 | day_edit | en | ✗ |');
  });

  it('measures Arabic share by letters only', () => {
    expect(arabicShare('زوروا المتحف المصري (Egyptian Museum)')).toBeGreaterThan(0.5);
    expect(arabicShare('Visit the museum')).toBe(0);
    expect(arabicShare('123 !!')).toBe(0);
  });
});

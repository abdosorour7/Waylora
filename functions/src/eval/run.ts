import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { GeminiProvider } from '../providers/geminiProvider.js';
import { OpenTripMapPlaceSource } from '../services/openTripMapPlaces.js';
import { formatReport, runScenario, scenarios, type ScenarioResult } from './evaluate.js';

/**
 * `npm run eval` (needs AI_API_KEY and AI_MODEL in the environment).
 * Optional: EVAL_ONLY=qa-01,edit-02 to run a subset; OPENTRIPMAP_API_KEY adds map places
 * (the trips outside Cairo need it).
 * Writes eval-results/<timestamp>.md and .json (git-ignored).
 * Uses real model calls: 33 scenarios ≈ 50 requests.
 */
async function main() {
  const apiKey = process.env.AI_API_KEY;
  const model = process.env.AI_MODEL;
  if (!apiKey || !model) {
    console.error('Set AI_API_KEY and AI_MODEL first (see functions/README.md).');
    process.exit(2);
  }
  const provider = new GeminiProvider({ apiKey, model, timeoutMs: 40_000 });
  const otmKey = process.env.OPENTRIPMAP_API_KEY;
  const source = otmKey ? new OpenTripMapPlaceSource({ apiKey: otmKey, onError: (e) => console.error('places:', String(e)) }) : null;
  const placesFor = source ? (city: string) => source.places(city) : undefined;
  const only = process.env.EVAL_ONLY?.split(',').map((s) => s.trim());
  const selected = only ? scenarios.filter((s) => only.includes(s.id)) : scenarios;

  const results: ScenarioResult[] = [];
  for (const scenario of selected) {
    const result = await runScenario(scenario, provider, new Date(), placesFor);
    results.push(result);
    const notes = result.turns.flatMap((t) => t.failures).join('; ');
    console.log(`${result.passed ? 'PASS' : 'FAIL'} ${scenario.id}${notes ? `  ${notes}` : ''}`);
  }

  const date = new Date().toISOString();
  const dir = 'eval-results';
  mkdirSync(dir, { recursive: true });
  const base = join(dir, date.replace(/[:.]/g, '-'));
  writeFileSync(`${base}.md`, formatReport(results, { model, date }));
  writeFileSync(`${base}.json`, JSON.stringify({ model, date, results }, null, 2));
  const passed = results.filter((r) => r.passed).length;
  console.log(`\n${passed}/${results.length} passed automatic checks. Report: ${base}.md`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

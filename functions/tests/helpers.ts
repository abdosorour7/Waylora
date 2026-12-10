import { randomUUID } from 'node:crypto';
import { createApp, type AppDeps } from '../src/app.js';
import { FakeProvider } from '../src/providers/fakeProvider.js';
import type { LlmProvider } from '../src/providers/llmProvider.js';
import { InMemoryQuotaStore } from '../src/services/quota.js';
import { InMemoryRequestCache } from '../src/services/requestCache.js';

export const NOW = new Date('2026-12-10T12:00:00Z');

/** Accepts `token-<uid>`; anything else is rejected like an invalid Firebase token. */
export async function fakeVerify(token: string) {
  if (!token.startsWith('token-')) throw new Error('invalid');
  return { uid: token.slice('token-'.length) };
}

export function setup(overrides: Partial<AppDeps> & { provider?: LlmProvider; dailyLimit?: number } = {}) {
  const provider = overrides.provider ?? new FakeProvider();
  const cache = (overrides.cache as InMemoryRequestCache | undefined) ?? new InMemoryRequestCache();
  const quota = overrides.quota ?? new InMemoryQuotaStore(overrides.dailyLimit ?? 50);
  let clock = NOW;
  const app = createApp({
    verifyIdToken: fakeVerify,
    getProvider: () => provider,
    quota,
    cache,
    now: () => clock,
    ...overrides,
  });
  return { app, provider, cache, quota, setNow: (d: Date) => (clock = d) };
}

export function body(extra: Record<string, unknown> = {}) {
  return { requestId: randomUUID(), locale: 'en', message: 'What can I see in Cairo?', ...extra };
}

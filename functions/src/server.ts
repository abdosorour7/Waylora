import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createApp, type Logger } from './app.js';
import { FakeProvider } from './providers/fakeProvider.js';
import { GeminiProvider } from './providers/geminiProvider.js';
import type { LlmProvider } from './providers/llmProvider.js';
import { GeoapifyPlaceSource } from './services/geoapifyPlaces.js';
import { FirestoreQuotaStore, InMemoryQuotaStore } from './services/quota.js';
import { FirestoreRequestCache, InMemoryRequestCache } from './services/requestCache.js';

/** Settings shared by every host (Cloud Functions, Vercel). Read once, on the first request. */
export interface ServerConfig {
  provider: string;
  apiKey: string;
  model: string;
  perUserDailyLimit: number;
  globalDailyLimit: number;
  /**
   * "firestore" needs server credentials. "memory" keeps quota and the request cache
   * per server instance (approximate limits) and skips the token revocation check,
   * which also needs credentials; for a free-tier model key only.
   */
  storage: 'firestore' | 'memory';
  /** Adds Geoapify places to the curated ones; empty means curated places only. */
  geoapifyApiKey: string;
}

/**
 * Wires the production app: Firebase Auth tokens, Firestore quota and request
 * cache, and the configured model. Call after firebase-admin's initializeApp().
 */
export function buildProductionApp(config: () => ServerConfig, logger: Logger) {
  let provider: LlmProvider | undefined;
  const settings = config();
  const inMemory = settings.storage === 'memory';
  const limits = { perUser: settings.perUserDailyLimit, global: settings.globalDailyLimit };
  return createApp({
    verifyIdToken: (token) => getAuth().verifyIdToken(token, !inMemory),
    getProvider: () => {
      if (provider) return provider;
      provider =
        settings.provider === 'fake'
          ? new FakeProvider()
          : new GeminiProvider({ apiKey: settings.apiKey, model: settings.model });
      return provider;
    },
    quota: inMemory ? new InMemoryQuotaStore(limits) : new FirestoreQuotaStore(getFirestore(), limits),
    cache: inMemory ? new InMemoryRequestCache() : new FirestoreRequestCache(getFirestore()),
    placeSource: settings.geoapifyApiKey
      ? new GeoapifyPlaceSource({
          apiKey: settings.geoapifyApiKey,
          onError: (error) => logger.error('places.geoapify_failed', { error: String(error).slice(0, 200) }),
        })
      : undefined,
    logger,
  });
}

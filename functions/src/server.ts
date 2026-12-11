import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createApp, type Logger } from './app.js';
import { FakeProvider } from './providers/fakeProvider.js';
import { GeminiProvider } from './providers/geminiProvider.js';
import type { LlmProvider } from './providers/llmProvider.js';
import { GeoapifyPlaceSource } from './services/geoapifyPlaces.js';
import type { PlaceSource } from './services/mapPlaces.js';
import { OpenTripMapPlaceSource } from './services/openTripMapPlaces.js';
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
  /** Map places beside the curated ones: OpenTripMap if set, else Geoapify, else none. */
  openTripMapApiKey: string;
  geoapifyApiKey: string;
}

function mapPlaceSource(settings: ServerConfig, logger: Logger): PlaceSource | undefined {
  const onError = (source: string) => (error: unknown) =>
    logger.error('places.source_failed', { source, error: String(error).slice(0, 200) });
  if (settings.openTripMapApiKey) {
    return new OpenTripMapPlaceSource({ apiKey: settings.openTripMapApiKey, onError: onError('opentripmap') });
  }
  if (settings.geoapifyApiKey) {
    return new GeoapifyPlaceSource({ apiKey: settings.geoapifyApiKey, onError: onError('geoapify') });
  }
  return undefined;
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
    placeSource: mapPlaceSource(settings, logger),
    logger,
  });
}

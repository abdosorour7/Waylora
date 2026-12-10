import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { defineInt, defineSecret, defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions';
import { onRequest } from 'firebase-functions/v2/https';
import { createApp } from './app.js';
import { FakeProvider } from './providers/fakeProvider.js';
import { GeminiProvider } from './providers/geminiProvider.js';
import type { LlmProvider } from './providers/llmProvider.js';
import { FirestoreQuotaStore } from './services/quota.js';
import { FirestoreRequestCache } from './services/requestCache.js';

const AI_API_KEY = defineSecret('AI_API_KEY');
const AI_PROVIDER = defineString('AI_PROVIDER', { default: 'gemini' });
const AI_MODEL = defineString('AI_MODEL');
const AI_DAILY_LIMIT = defineInt('AI_DAILY_LIMIT', { default: 50 });
const AI_GLOBAL_DAILY_LIMIT = defineInt('AI_GLOBAL_DAILY_LIMIT', { default: 2000 });

initializeApp();

let app: ReturnType<typeof createApp> | undefined;
let provider: LlmProvider | undefined;

function getApp() {
  if (app) return app;
  const db = getFirestore();
  app = createApp({
    verifyIdToken: (token) => getAuth().verifyIdToken(token, true),
    getProvider: () => {
      if (provider) return provider;
      provider =
        AI_PROVIDER.value() === 'fake'
          ? new FakeProvider()
          : new GeminiProvider({ apiKey: AI_API_KEY.value(), model: AI_MODEL.value() });
      return provider;
    },
    quota: new FirestoreQuotaStore(db, {
      perUser: AI_DAILY_LIMIT.value(),
      global: AI_GLOBAL_DAILY_LIMIT.value(),
    }),
    cache: new FirestoreRequestCache(db),
    logger: {
      info: (message, data) => logger.info(message, data),
      error: (message, data) => logger.error(message, data),
    },
  });
  return app;
}

/** HTTPS endpoint: POST https://<region>-<project>.cloudfunctions.net/ai/v1/chat */
export const ai = onRequest(
  {
    region: 'europe-west1',
    secrets: [AI_API_KEY],
    timeoutSeconds: 60,
    memory: '512MiB',
    maxInstances: 5,
    // Bearer-token auth (no cookies), so allowing any origin does not expose sessions.
    cors: true,
  },
  (req, res) => getApp()(req, res),
);

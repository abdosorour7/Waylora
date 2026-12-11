import { initializeApp } from 'firebase-admin/app';
import { defineInt, defineSecret, defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions';
import { onRequest } from 'firebase-functions/v2/https';
import { buildProductionApp } from './server.js';

const AI_API_KEY = defineSecret('AI_API_KEY');
const AI_PROVIDER = defineString('AI_PROVIDER', { default: 'gemini' });
const AI_MODEL = defineString('AI_MODEL');
const AI_DAILY_LIMIT = defineInt('AI_DAILY_LIMIT', { default: 50 });
const AI_GLOBAL_DAILY_LIMIT = defineInt('AI_GLOBAL_DAILY_LIMIT', { default: 2000 });
const GEOAPIFY_API_KEY = defineString('GEOAPIFY_API_KEY', { default: '' });
const OPENTRIPMAP_API_KEY = defineString('OPENTRIPMAP_API_KEY', { default: '' });

initializeApp();

let app: ReturnType<typeof buildProductionApp> | undefined;

function getApp() {
  app ??= buildProductionApp(
    () => ({
      provider: AI_PROVIDER.value(),
      apiKey: AI_API_KEY.value(),
      model: AI_MODEL.value(),
      perUserDailyLimit: AI_DAILY_LIMIT.value(),
      globalDailyLimit: AI_GLOBAL_DAILY_LIMIT.value(),
      storage: 'firestore',
      openTripMapApiKey: OPENTRIPMAP_API_KEY.value(),
      geoapifyApiKey: GEOAPIFY_API_KEY.value(),
    }),
    {
      info: (message, data) => logger.info(message, data),
      error: (message, data) => logger.error(message, data),
    },
  );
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

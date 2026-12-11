import express, { type NextFunction, type Request, type Response } from 'express';
import { cert, initializeApp } from 'firebase-admin/app';
import type { Logger } from './app.js';
import { sendError } from './http/errors.js';
import { buildProductionApp } from './server.js';

/**
 * Vercel entry (api/index.js re-exports this). Same app as the Cloud Function,
 * configured from environment variables instead of Firebase parameters:
 *   FIREBASE_SERVICE_ACCOUNT  optional service account JSON (raw or base64); without it quota
 *                             and the request cache are kept in memory (see ServerConfig.storage)
 *   FIREBASE_PROJECT_ID       default waylora-4a845
 *   AI_API_KEY, AI_MODEL, AI_PROVIDER, AI_DAILY_LIMIT, AI_GLOBAL_DAILY_LIMIT
 *   OPENTRIPMAP_API_KEY       optional; adds map places to the curated ones
 *   GEOAPIFY_API_KEY          optional fallback map source when OpenTripMap is not set
 */

/** Project of the app's Firebase Auth; tokens from any other project are rejected. */
const FIREBASE_PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'waylora-4a845';

function serviceAccount(): Record<string, string> | null {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT?.trim();
  if (!raw) return null;
  const text = raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  return JSON.parse(text);
}

const intEnv = (name: string, fallback: number) => {
  const value = Number.parseInt(process.env[name] ?? '', 10);
  return Number.isFinite(value) && value > 0 ? value : fallback;
};

// Structured lines; Vercel shows them in the function logs.
const logger: Logger = {
  info: (message, data) => console.log(JSON.stringify({ severity: 'INFO', message, ...data })),
  error: (message, data) => console.error(JSON.stringify({ severity: 'ERROR', message, ...data })),
};

let app: ReturnType<typeof buildProductionApp> | undefined;

function getApp() {
  if (app) return app;
  const account = serviceAccount();
  // Without credentials, ID tokens are still verified (Google's public keys and the project id).
  initializeApp(account ? { credential: cert(account) } : { projectId: FIREBASE_PROJECT_ID });
  app = buildProductionApp(
    () => ({
      provider: process.env.AI_PROVIDER || 'gemini',
      apiKey: process.env.AI_API_KEY ?? '',
      model: process.env.AI_MODEL ?? '',
      perUserDailyLimit: intEnv('AI_DAILY_LIMIT', 50),
      globalDailyLimit: intEnv('AI_GLOBAL_DAILY_LIMIT', 2000),
      storage: account ? 'firestore' : 'memory',
      openTripMapApiKey: process.env.OPENTRIPMAP_API_KEY ?? '',
      geoapifyApiKey: process.env.GEOAPIFY_API_KEY ?? '',
    }),
    logger,
  );
  return app;
}

const server = express();
server.disable('x-powered-by');

// Bearer-token auth (no cookies), so allowing any origin does not expose sessions.
server.use((req: Request, res: Response, next: NextFunction) => {
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Headers', 'Authorization, Content-Type');
  res.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
  if (req.method === 'OPTIONS') {
    res.status(204).end();
    return;
  }
  next();
});

server.get('/health', (_req, res) => res.json({ ok: true }));

server.use((req: Request, res: Response, next: NextFunction) => {
  try {
    getApp()(req, res, next);
  } catch (error) {
    logger.error('server.misconfigured', { error: String(error) });
    sendError(res, 500, 'internal', 'Something went wrong. Try again.');
  }
});

export default server;

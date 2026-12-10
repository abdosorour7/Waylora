import express, { type NextFunction, type Request, type Response } from 'express';
import { sendError } from './http/errors.js';
import { requireAuth, type AuthedLocals, type VerifyIdToken } from './middleware/auth.js';
import { ProviderError, type LlmProvider } from './providers/llmProvider.js';
import { chatRequestSchema } from './schemas/chat.js';
import { handleChat, newMetrics } from './services/chatService.js';
import type { QuotaStore } from './services/quota.js';
import type { PlaceSource } from './services/geoapifyPlaces.js';
import type { RequestCache } from './services/requestCache.js';

export interface Logger {
  info(message: string, data?: Record<string, unknown>): void;
  error(message: string, data?: Record<string, unknown>): void;
}

export interface AppDeps {
  verifyIdToken: VerifyIdToken;
  /** Resolved per request so secrets are read at runtime, not at deploy-time analysis. */
  getProvider: () => LlmProvider;
  quota: QuotaStore;
  cache: RequestCache;
  /** Extra places from the map database; curated places only when absent. */
  placeSource?: PlaceSource;
  now?: () => Date;
  logger?: Logger;
}

const silent: Logger = { info: () => {}, error: () => {} };

export function createApp(deps: AppDeps) {
  const now = deps.now ?? (() => new Date());
  const log = deps.logger ?? silent;
  const app = express();
  app.disable('x-powered-by');
  app.use(express.json({ limit: '64kb' }));

  app.post('/v1/chat', requireAuth(deps.verifyIdToken), async (req: Request, res: Response<unknown, AuthedLocals>) => {
    const uid = res.locals.uid;
    const parsed = chatRequestSchema.safeParse(req.body);
    if (!parsed.success) {
      return sendError(res, 422, 'invalid_request', 'The request is not valid.', {
        details: parsed.error.issues.map((i) => ({ path: i.path.join('.'), message: i.message })),
      });
    }
    const request = parsed.data;
    const { requestId } = request;

    const reservation = await deps.cache.reserve(uid, requestId, now());
    if (reservation.state === 'done') {
      log.info('chat.cache_hit', { requestId });
      return res.status(200).json(reservation.response);
    }
    if (reservation.state === 'pending') {
      return sendError(res, 409, 'request_in_progress', 'This message is still being answered.', {
        retryAfterSeconds: 5,
      });
    }

    const started = Date.now();
    const metrics = newMetrics();
    try {
      const quota = await deps.quota.consume(uid, now());
      if (!quota.allowed) {
        await deps.cache.release(uid, requestId);
        if (quota.blockedBy === 'global') {
          log.error('chat.global_cap_reached', { requestId });
          return sendError(res, 503, 'capacity_reached', 'The assistant has reached its limit for today.', {
            retryAfterSeconds: quota.retryAfterSeconds,
          });
        }
        return sendError(res, 429, 'quota_exceeded', 'You have reached today\'s message limit.', {
          retryAfterSeconds: quota.retryAfterSeconds,
        });
      }

      const mapPlaces = deps.placeSource ? await deps.placeSource.places() : [];
      const response = await handleChat(request, deps.getProvider(), now(), metrics, mapPlaces);
      // Usage for quota tuning and cost tracking; no user id or message text.
      log.info('chat.completed', {
        requestId,
        action: response.action,
        latencyMs: Date.now() - started,
        ...metrics,
      });
      try {
        await deps.cache.complete(uid, requestId, response, now());
      } catch (error) {
        // The answer exists; returning it beats failing. A retry will call the model again.
        log.error('chat.cache_complete_failed', { requestId, error: String(error) });
      }
      return res.status(200).json(response);
    } catch (error) {
      await deps.cache.release(uid, requestId).catch(() => {});
      log.info('chat.failed_usage', { requestId, latencyMs: Date.now() - started, ...metrics });
      return sendProviderFailure(res, error, requestId, log);
    }
  });

  app.use((_req: Request, res: Response) => sendError(res, 404, 'not_found', 'Not found.'));

  // Body-parser failures (malformed JSON, oversized body) and anything unexpected.
  app.use((error: unknown, _req: Request, res: Response, _next: NextFunction) => {
    const type = (error as { type?: string })?.type;
    if (type === 'entity.too.large') return sendError(res, 413, 'payload_too_large', 'The message is too large.');
    if (type === 'entity.parse.failed') return sendError(res, 400, 'bad_request', 'The request body is not valid JSON.');
    log.error('http.unhandled', { error: String(error) });
    return sendError(res, 500, 'internal', 'Something went wrong. Try again.');
  });

  return app;
}

function sendProviderFailure(res: Response, error: unknown, requestId: string, log: Logger) {
  if (error instanceof ProviderError) {
    log.error('chat.provider_failed', { requestId, kind: error.kind });
    switch (error.kind) {
      case 'rate_limited':
        return sendError(res, 503, 'model_rate_limited', 'The assistant is busy. Try again shortly.', {
          retryAfterSeconds: error.retryAfterSeconds ?? 30,
        });
      case 'timeout':
      case 'unavailable':
      case 'empty_response':
        return sendError(res, 503, 'model_unavailable', 'The assistant is unavailable. Try again.', {
          retryAfterSeconds: 10,
        });
      case 'invalid_output':
        return sendError(res, 503, 'model_invalid_output', 'The assistant could not build a valid answer. Try rephrasing.', {
          retryAfterSeconds: 0,
        });
      case 'misconfigured':
        return sendError(res, 500, 'internal', 'Something went wrong. Try again.');
    }
  }
  log.error('chat.failed', { requestId, error: String(error) });
  return sendError(res, 500, 'internal', 'Something went wrong. Try again.');
}

import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { FakeProvider } from '../src/providers/fakeProvider.js';
import { ProviderError } from '../src/providers/llmProvider.js';
import type { RequestCache } from '../src/services/requestCache.js';
import { InMemoryRequestCache } from '../src/services/requestCache.js';
import { body, json, setup } from './helpers.js';

const post = (app: ReturnType<typeof setup>['app'], payload: unknown, token: string | null = 'token-alice') => {
  const r = request(app).post('/v1/chat');
  if (token) r.set('Authorization', `Bearer ${token}`);
  return r.send(payload as object);
};

describe('authentication', () => {
  it('rejects a request without a token', async () => {
    const { app, provider } = setup();
    const res = await post(app, body(), null);
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('unauthenticated');
    expect((provider as FakeProvider).calls).toHaveLength(0);
  });

  it('rejects an invalid token', async () => {
    const { app } = setup();
    const res = await post(app, body(), 'forged');
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('invalid_token');
  });

  it('does not accept a client-supplied userId', async () => {
    const { app } = setup();
    const res = await post(app, body({ userId: 'bob' }));
    expect(res.status).toBe(422);
  });
});

describe('request validation', () => {
  it('rejects a missing requestId', async () => {
    const { app } = setup();
    const res = await post(app, { locale: 'en', message: 'hi' });
    expect(res.status).toBe(422);
    expect(res.body.error.details.some((d: { path: string }) => d.path === 'requestId')).toBe(true);
  });

  it('rejects a message over the length limit', async () => {
    const { app } = setup();
    const res = await post(app, body({ message: 'a'.repeat(2001) }));
    expect(res.status).toBe(422);
  });

  it('rejects too many history messages', async () => {
    const { app } = setup();
    const recentMessages = Array.from({ length: 13 }, () => ({ role: 'user', text: 'x' }));
    const res = await post(app, body({ context: { recentMessages } }));
    expect(res.status).toBe(422);
  });

  it('rejects unknown preference fields', async () => {
    const { app } = setup();
    const res = await post(app, body({ context: { preferences: { destination: 'cairo', isAdmin: true } } }));
    expect(res.status).toBe(422);
  });

  it('returns 413 for an oversized body', async () => {
    const { app } = setup();
    const res = await post(app, body({ message: 'a'.repeat(70_000) }));
    expect(res.status).toBe(413);
  });

  it('returns 400 for malformed JSON', async () => {
    const { app } = setup();
    const res = await request(app)
      .post('/v1/chat')
      .set('Authorization', 'Bearer token-alice')
      .set('Content-Type', 'application/json')
      .send('{"requestId":');
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('bad_request');
  });
});

describe('chat', () => {
  it('returns a model answer with grounded context', async () => {
    const { app, provider } = setup();
    const res = await post(
      app,
      body({
        locale: 'ar',
        message: 'كم سعر تذكرة المتحف المصري؟',
        context: { preferences: { destination: 'cairo', travelers: 2 } },
      }),
    );
    expect(res.status).toBe(200);
    expect(res.body.action).toBe('answer');
    expect(res.body.reply).toContain('المتحف المصري');
    expect(res.body.preferences).toEqual({ destination: 'cairo', travelers: 2 });

    const call = (provider as FakeProvider).calls[0];
    expect(call.system).toContain('id=egyptian_museum');
    expect(call.system).toContain('Reply in Arabic');
    expect(call.system).toMatch(/<untrusted>[\s\S]*"travelers":2[\s\S]*<\/untrusted>/);
    expect(call.messages.at(-1)).toEqual({ role: 'user', text: 'كم سعر تذكرة المتحف المصري؟' });
  });

  it('lists places named in the reply as sources, in English or Arabic', async () => {
    const provider = new FakeProvider(() => json({ reply: 'Visit the Pyramids of Giza, then خان الخليلي.' }));
    const { app } = setup({ provider });
    const res = await post(app, body());
    expect(res.body.sources).toEqual([
      { placeId: 'khan_el_khalili', url: null },
      { placeId: 'giza_pyramids', url: 'https://egymonuments.gov.eg/en/archaeological-sites/giza-plateau' },
    ]);
  });

  it('drops leading assistant turns from history', async () => {
    const { app, provider } = setup();
    await post(
      app,
      body({
        context: {
          recentMessages: [
            { role: 'assistant', text: 'Welcome!' },
            { role: 'user', text: 'Hi' },
            { role: 'assistant', text: 'Where to?' },
          ],
        },
      }),
    );
    const roles = (provider as FakeProvider).calls[0].messages.map((m) => m.role);
    expect(roles).toEqual(['user', 'assistant', 'user']);
  });

  it('returns 404 for unknown routes', async () => {
    const { app } = setup();
    const res = await request(app).get('/v1/sessions');
    expect(res.status).toBe(404);
  });
});

describe('requestId idempotency', () => {
  it('returns the cached answer without calling the model again', async () => {
    const { app, provider } = setup();
    const payload = body();
    const first = await post(app, payload);
    const second = await post(app, payload);
    expect(second.status).toBe(200);
    expect(second.body).toEqual(first.body);
    expect((provider as FakeProvider).calls).toHaveLength(1);
  });

  it('never serves one user\'s cached answer to another user', async () => {
    const { app, provider } = setup();
    const payload = body();
    await post(app, payload, 'token-alice');
    const res = await post(app, payload, 'token-bob');
    expect(res.status).toBe(200);
    expect((provider as FakeProvider).calls).toHaveLength(2);
  });

  it('answers 409 while the same request is still running', async () => {
    const cache = new InMemoryRequestCache();
    const { app } = setup({ cache });
    const payload = body();
    await cache.reserve('alice', payload.requestId as string, new Date('2026-12-10T12:00:00Z'));
    const res = await post(app, payload);
    expect(res.status).toBe(409);
    expect(res.headers['retry-after']).toBe('5');
  });

  it('still returns the answer when saving it to the cache fails', async () => {
    const inner = new InMemoryRequestCache();
    const cache: RequestCache = {
      reserve: (...a) => inner.reserve(...a),
      release: (...a) => inner.release(...a),
      complete: async () => {
        throw new Error('firestore down');
      },
    };
    const { app } = setup({ cache });
    const res = await post(app, body());
    expect(res.status).toBe(200);
  });
});

describe('quota', () => {
  it('blocks requests over the daily limit with Retry-After', async () => {
    const { app, provider } = setup({ dailyLimit: 2 });
    expect((await post(app, body())).status).toBe(200);
    expect((await post(app, body())).status).toBe(200);
    const res = await post(app, body());
    expect(res.status).toBe(429);
    expect(res.body.error.code).toBe('quota_exceeded');
    expect(Number(res.headers['retry-after'])).toBe(12 * 60 * 60);
    expect((provider as FakeProvider).calls).toHaveLength(2);
  });

  it('does not charge quota for a cached retry', async () => {
    const { app } = setup({ dailyLimit: 1 });
    const payload = body();
    expect((await post(app, payload)).status).toBe(200);
    expect((await post(app, payload)).status).toBe(200);
  });

  it('counts quota per user', async () => {
    const { app } = setup({ dailyLimit: 1 });
    expect((await post(app, body(), 'token-alice')).status).toBe(200);
    expect((await post(app, body(), 'token-bob')).status).toBe(200);
  });

  it('stops everyone with 503 capacity_reached once the app-wide cap is hit', async () => {
    const { app, provider } = setup({ dailyLimit: 10, globalLimit: 2 });
    expect((await post(app, body(), 'token-alice')).status).toBe(200);
    expect((await post(app, body(), 'token-bob')).status).toBe(200);
    const res = await post(app, body(), 'token-alice');
    expect(res.status).toBe(503);
    expect(res.body.error.code).toBe('capacity_reached');
    expect(Number(res.headers['retry-after'])).toBeGreaterThan(0);
    expect((provider as FakeProvider).calls).toHaveLength(2);
  });

  it('logs usage without the message text or user id', async () => {
    const lines: Array<[string, Record<string, unknown> | undefined]> = [];
    const provider = new FakeProvider(() => ({
      ...json({ reply: 'ok' }),
      usage: { inputTokens: 120, outputTokens: 30 },
    }));
    const { app } = setup({
      provider,
      logger: { info: (m, d) => lines.push([m, d]), error: (m, d) => lines.push([m, d]) },
    });
    const payload = body({ message: 'secret plans for my trip' });
    expect((await post(app, payload)).status).toBe(200);
    const done = lines.find(([m]) => m === 'chat.completed')?.[1];
    expect(done).toMatchObject({ attempts: 1, inputTokens: 120, outputTokens: 30 });
    expect(typeof done?.latencyMs).toBe('number');
    const dump = JSON.stringify(lines);
    expect(dump).not.toContain('secret plans');
    expect(dump).not.toContain('alice');
  });

  it('resets on the next UTC day', async () => {
    const { app, setNow } = setup({ dailyLimit: 1 });
    expect((await post(app, body())).status).toBe(200);
    expect((await post(app, body())).status).toBe(429);
    setNow(new Date('2026-12-11T00:00:01Z'));
    expect((await post(app, body())).status).toBe(200);
  });
});

describe('provider failures', () => {
  it('maps a model rate limit to 503 and allows a retry with the same requestId', async () => {
    let fail = true;
    const provider = new FakeProvider(() => {
      if (fail) throw new ProviderError('rate_limited', 'limit', 42);
      return json({ reply: 'ok' });
    });
    const { app } = setup({ provider });
    const payload = body();
    const first = await post(app, payload);
    expect(first.status).toBe(503);
    expect(first.body.error.code).toBe('model_rate_limited');
    expect(first.headers['retry-after']).toBe('42');

    fail = false;
    const retry = await post(app, payload);
    expect(retry.status).toBe(200);
    expect(retry.body.reply).toBe('ok');
  });

  it('maps a timeout to 503 model_unavailable', async () => {
    const provider = new FakeProvider(() => {
      throw new ProviderError('timeout', 'slow');
    });
    const { app } = setup({ provider });
    const res = await post(app, body());
    expect(res.status).toBe(503);
    expect(res.body.error.code).toBe('model_unavailable');
  });

  it('hides configuration errors behind a generic 500', async () => {
    const { app } = setup({
      getProvider: () => {
        throw new ProviderError('misconfigured', 'AI_API_KEY is not set');
      },
    });
    const res = await post(app, body());
    expect(res.status).toBe(500);
    expect(JSON.stringify(res.body)).not.toContain('AI_API_KEY');
  });
});

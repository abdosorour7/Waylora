import request from 'supertest';
import { describe, expect, it } from 'vitest';
import server from '../src/vercel.js';

describe('Vercel entry', () => {
  it('answers the health check without touching Firebase', async () => {
    const res = await request(server).get('/health');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ ok: true });
  });

  it('answers CORS preflight for the chat endpoint', async () => {
    const res = await request(server).options('/v1/chat');
    expect(res.status).toBe(204);
    expect(res.headers['access-control-allow-origin']).toBe('*');
    expect(res.headers['access-control-allow-headers']).toContain('Authorization');
  });

  it('still requires a Firebase login when running without a service account', async () => {
    delete process.env.FIREBASE_SERVICE_ACCOUNT;
    const missing = await request(server).post('/v1/chat').send({});
    expect(missing.status).toBe(401);
    expect(missing.body.error.code).toBe('unauthenticated');

    const forged = await request(server).post('/v1/chat').set('Authorization', 'Bearer not-a-token').send({});
    expect(forged.status).toBe(401);
    expect(forged.body.error.code).toBe('invalid_token');
  });
});

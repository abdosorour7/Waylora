import { randomUUID } from 'node:crypto';
import { deleteApp, initializeApp, type App } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { FirestoreQuotaStore } from '../src/services/quota.js';
import { FirestoreRequestCache, PENDING_STALE_MS } from '../src/services/requestCache.js';
import type { ChatResponse } from '../src/schemas/chat.js';

/**
 * Runs only against the Firestore emulator: `npm run test:emulator`.
 * Plain `npm test` skips it, so the suite still works without Java.
 */
const emulator = process.env.FIRESTORE_EMULATOR_HOST;

describe.skipIf(!emulator)('Firestore stores (emulator)', () => {
  let app: App;
  let db: Firestore;

  beforeAll(() => {
    app = initializeApp({ projectId: 'demo-waylora' }, `stores-${randomUUID()}`);
    db = getFirestore(app);
  });
  afterAll(() => deleteApp(app));

  const now = new Date('2026-12-10T12:00:00Z');
  const uid = () => `user-${randomUUID()}`;

  describe('FirestoreQuotaStore', () => {
    it('counts per user per UTC day and resets the next day', async () => {
      const store = new FirestoreQuotaStore(db, { perUser: 2, global: 1_000_000 });
      const u = uid();
      expect((await store.consume(u, now)).allowed).toBe(true);
      expect((await store.consume(u, now)).allowed).toBe(true);
      const blocked = await store.consume(u, now);
      expect(blocked).toMatchObject({ allowed: false, blockedBy: 'user', retryAfterSeconds: 12 * 60 * 60 });
      expect((await store.consume(u, new Date('2026-12-11T00:00:01Z'))).allowed).toBe(true);
    });

    it('never lets concurrent requests exceed the limit', async () => {
      const store = new FirestoreQuotaStore(db, { perUser: 5, global: 1_000_000 });
      const u = uid();
      const results = await Promise.all(Array.from({ length: 8 }, () => store.consume(u, now)));
      expect(results.filter((r) => r.allowed)).toHaveLength(5);
      expect((await db.collection('ai_quota').doc(u).get()).data()).toMatchObject({ day: '2026-12-10', count: 5 });
    }, 60_000); // contended transactions retry slowly on the emulator

    it('applies the app-wide cap across users', async () => {
      // A fresh day so the shared global counter starts at zero for this test.
      const day = new Date('2031-01-01T08:00:00Z');
      const store = new FirestoreQuotaStore(db, { perUser: 10, global: 3 });
      for (let i = 0; i < 3; i++) expect((await store.consume(uid(), day)).allowed).toBe(true);
      expect(await store.consume(uid(), day)).toMatchObject({ allowed: false, blockedBy: 'global' });
    });
  });

  describe('FirestoreRequestCache', () => {
    const response = { requestId: 'x', reply: 'cached' } as unknown as ChatResponse;

    it('reserves once, reports pending, then returns the stored answer', async () => {
      const cache = new FirestoreRequestCache(db);
      const u = uid();
      const id = randomUUID();
      expect(await cache.reserve(u, id, now)).toEqual({ state: 'reserved' });
      expect(await cache.reserve(u, id, now)).toEqual({ state: 'pending' });
      await cache.complete(u, id, response, now);
      expect(await cache.reserve(u, id, now)).toEqual({ state: 'done', response });
    });

    it('allows only one of many concurrent reservations', async () => {
      const cache = new FirestoreRequestCache(db);
      const u = uid();
      const id = randomUUID();
      const results = await Promise.all(Array.from({ length: 8 }, () => cache.reserve(u, id, now)));
      expect(results.filter((r) => r.state === 'reserved')).toHaveLength(1);
    }, 60_000);

    it('scopes entries to the user and frees released or stale reservations', async () => {
      const cache = new FirestoreRequestCache(db);
      const id = randomUUID();
      const alice = uid();
      expect(await cache.reserve(alice, id, now)).toEqual({ state: 'reserved' });
      expect(await cache.reserve(uid(), id, now)).toEqual({ state: 'reserved' });

      await cache.release(alice, id);
      expect(await cache.reserve(alice, id, now)).toEqual({ state: 'reserved' });

      const later = new Date(now.getTime() + PENDING_STALE_MS + 1000);
      expect(await cache.reserve(alice, id, later)).toEqual({ state: 'reserved' });
    });

    it('stores a Timestamp for the TTL policy', async () => {
      const cache = new FirestoreRequestCache(db);
      const u = uid();
      const id = randomUUID();
      await cache.reserve(u, id, now);
      const data = (await db.collection('ai_request_cache').doc(`${u}_${id}`).get()).data();
      expect(data?.expiresAtTs?.toDate?.().getTime()).toBe(now.getTime() + 24 * 60 * 60 * 1000);
    });
  });
});

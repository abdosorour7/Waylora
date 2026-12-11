import type { Firestore } from 'firebase-admin/firestore';
import type { ChatResponse } from '../schemas/chat.js';

export const CACHE_TTL_MS = 24 * 60 * 60 * 1000;
/** A reservation older than this is treated as abandoned (the function timed out or crashed). */
export const PENDING_STALE_MS = 2 * 60 * 1000;

export type Reservation =
  | { state: 'reserved' }
  | { state: 'pending' }
  | { state: 'done'; response: ChatResponse };

/**
 * Idempotency for `requestId`, always scoped to the authenticated uid so one
 * user can never receive another user's cached answer.
 */
export interface RequestCache {
  reserve(uid: string, requestId: string, now: Date): Promise<Reservation>;
  complete(uid: string, requestId: string, response: ChatResponse, now: Date): Promise<void>;
  release(uid: string, requestId: string): Promise<void>;
}

interface Entry {
  uid: string;
  state: 'pending' | 'done';
  response?: ChatResponse;
  createdAt: number;
  expiresAt: number;
}

function evaluate(entry: Entry | undefined, now: Date): Reservation | null {
  if (!entry || entry.expiresAt <= now.getTime()) return null;
  if (entry.state === 'done' && entry.response) return { state: 'done', response: entry.response };
  if (now.getTime() - entry.createdAt < PENDING_STALE_MS) return { state: 'pending' };
  return null;
}

const pendingEntry = (uid: string, now: Date): Entry => ({
  uid,
  state: 'pending',
  createdAt: now.getTime(),
  expiresAt: now.getTime() + CACHE_TTL_MS,
});

/**
 * `ai_request_cache/{uid}_{requestId}`. `expiresAtTs` is a Timestamp field
 * meant for a Firestore TTL policy; `expiresAt` (millis) drives the logic.
 */
export class FirestoreRequestCache implements RequestCache {
  constructor(private readonly db: Firestore) {}

  private ref(uid: string, requestId: string) {
    return this.db.collection('ai_request_cache').doc(`${uid}_${requestId}`);
  }

  reserve(uid: string, requestId: string, now: Date): Promise<Reservation> {
    const ref = this.ref(uid, requestId);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const existing = evaluate(snap.data() as Entry | undefined, now);
      if (existing) return existing;
      const entry = pendingEntry(uid, now);
      tx.set(ref, { ...entry, expiresAtTs: new Date(entry.expiresAt) });
      return { state: 'reserved' as const };
    });
  }

  async complete(uid: string, requestId: string, response: ChatResponse): Promise<void> {
    await this.ref(uid, requestId).update({ state: 'done', response });
  }

  async release(uid: string, requestId: string): Promise<void> {
    await this.ref(uid, requestId).delete();
  }
}

export class InMemoryRequestCache implements RequestCache {
  readonly entries = new Map<string, Entry>();

  async reserve(uid: string, requestId: string, now: Date): Promise<Reservation> {
    const key = `${uid}_${requestId}`;
    const existing = evaluate(this.entries.get(key), now);
    if (existing) return existing;
    this.entries.set(key, pendingEntry(uid, now));
    return { state: 'reserved' };
  }

  async complete(uid: string, requestId: string, response: ChatResponse): Promise<void> {
    const entry = this.entries.get(`${uid}_${requestId}`);
    if (entry) Object.assign(entry, { state: 'done', response });
  }

  async release(uid: string, requestId: string): Promise<void> {
    this.entries.delete(`${uid}_${requestId}`);
  }
}

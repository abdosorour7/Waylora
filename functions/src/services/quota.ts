import type { Firestore } from 'firebase-admin/firestore';

export interface QuotaDecision {
  allowed: boolean;
  remaining: number;
  /** Seconds until the counter resets (next UTC midnight). */
  retryAfterSeconds: number;
}

export interface QuotaStore {
  /** Counts one model request for `uid`, unless the daily limit is already reached. */
  consume(uid: string, now: Date): Promise<QuotaDecision>;
}

const utcDay = (now: Date) => now.toISOString().slice(0, 10);

function secondsToUtcMidnight(now: Date): number {
  const next = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1);
  return Math.max(1, Math.ceil((next - now.getTime()) / 1000));
}

function decide(count: number, limit: number, now: Date): QuotaDecision {
  return {
    allowed: count < limit,
    remaining: Math.max(0, limit - count - 1),
    retryAfterSeconds: secondsToUtcMidnight(now),
  };
}

/** `ai_quota/{uid}` = { day, count }. Client access is denied by Firestore rules. */
export class FirestoreQuotaStore implements QuotaStore {
  constructor(
    private readonly db: Firestore,
    private readonly dailyLimit: number,
  ) {}

  consume(uid: string, now: Date): Promise<QuotaDecision> {
    const ref = this.db.collection('ai_quota').doc(uid);
    const day = utcDay(now);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const data = snap.data();
      const count = data?.day === day ? Number(data.count ?? 0) : 0;
      const decision = decide(count, this.dailyLimit, now);
      if (decision.allowed) tx.set(ref, { day, count: count + 1, updatedAt: now });
      return decision;
    });
  }
}

export class InMemoryQuotaStore implements QuotaStore {
  private readonly counts = new Map<string, { day: string; count: number }>();

  constructor(private readonly dailyLimit: number) {}

  async consume(uid: string, now: Date): Promise<QuotaDecision> {
    const day = utcDay(now);
    const entry = this.counts.get(uid);
    const count = entry?.day === day ? entry.count : 0;
    const decision = decide(count, this.dailyLimit, now);
    if (decision.allowed) this.counts.set(uid, { day, count: count + 1 });
    return decision;
  }
}

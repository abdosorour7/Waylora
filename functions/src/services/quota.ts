import type { DocumentData, Firestore } from 'firebase-admin/firestore';

export interface QuotaLimits {
  /** Model requests per user per UTC day. */
  perUser: number;
  /** Model requests for the whole app per UTC day (protects the provider bill). */
  global: number;
}

export interface QuotaDecision {
  allowed: boolean;
  /** Which limit blocked the request, when it was blocked. */
  blockedBy: 'user' | 'global' | null;
  /** Seconds until the counters reset (next UTC midnight). */
  retryAfterSeconds: number;
}

export interface QuotaStore {
  /** Counts one model request for `uid`, unless a daily limit is already reached. */
  consume(uid: string, now: Date): Promise<QuotaDecision>;
}

const utcDay = (now: Date) => now.toISOString().slice(0, 10);

export function secondsToUtcMidnight(now: Date): number {
  const next = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1);
  return Math.max(1, Math.ceil((next - now.getTime()) / 1000));
}

function decide(userCount: number, globalCount: number, limits: QuotaLimits, now: Date): QuotaDecision {
  const blockedBy = globalCount >= limits.global ? 'global' : userCount >= limits.perUser ? 'user' : null;
  return { allowed: blockedBy === null, blockedBy, retryAfterSeconds: secondsToUtcMidnight(now) };
}

/**
 * `ai_quota/{uid}` and `ai_usage/global` = { day, count }, updated in one
 * transaction so neither counter can be exceeded under concurrent requests.
 * Client access to both collections is denied by Firestore rules.
 */
export class FirestoreQuotaStore implements QuotaStore {
  constructor(
    private readonly db: Firestore,
    private readonly limits: QuotaLimits,
  ) {}

  consume(uid: string, now: Date): Promise<QuotaDecision> {
    const userRef = this.db.collection('ai_quota').doc(uid);
    const globalRef = this.db.collection('ai_usage').doc('global');
    const day = utcDay(now);
    return this.db.runTransaction(async (tx) => {
      const [userSnap, globalSnap] = await tx.getAll(userRef, globalRef);
      const count = (data: DocumentData | undefined) =>
        data?.day === day ? Number(data.count ?? 0) : 0;
      const userCount = count(userSnap.data());
      const globalCount = count(globalSnap.data());
      const decision = decide(userCount, globalCount, this.limits, now);
      if (decision.allowed) {
        tx.set(userRef, { day, count: userCount + 1, updatedAt: now });
        tx.set(globalRef, { day, count: globalCount + 1, updatedAt: now });
      }
      return decision;
    });
  }
}

export class InMemoryQuotaStore implements QuotaStore {
  private readonly counts = new Map<string, { day: string; count: number }>();
  private global = { day: '', count: 0 };

  constructor(private readonly limits: QuotaLimits) {}

  async consume(uid: string, now: Date): Promise<QuotaDecision> {
    const day = utcDay(now);
    const entry = this.counts.get(uid);
    const userCount = entry?.day === day ? entry.count : 0;
    const globalCount = this.global.day === day ? this.global.count : 0;
    const decision = decide(userCount, globalCount, this.limits, now);
    if (decision.allowed) {
      this.counts.set(uid, { day, count: userCount + 1 });
      this.global = { day, count: globalCount + 1 };
    }
    return decision;
  }
}

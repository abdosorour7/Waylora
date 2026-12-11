import type { NextFunction, Request, Response } from 'express';
import { sendError } from '../http/errors.js';

export type VerifyIdToken = (token: string) => Promise<{ uid: string }>;

export interface AuthedLocals {
  uid: string;
}

/** Requires `Authorization: Bearer <Firebase ID token>`; identity comes only from the token. */
export function requireAuth(verify: VerifyIdToken) {
  return async (req: Request, res: Response<unknown, AuthedLocals>, next: NextFunction) => {
    const header = req.get('authorization') ?? '';
    const match = /^Bearer\s+(\S+)$/i.exec(header);
    if (!match) return sendError(res, 401, 'unauthenticated', 'Sign in to use the assistant.');
    try {
      const { uid } = await verify(match[1]);
      res.locals.uid = uid;
      return next();
    } catch {
      return sendError(res, 401, 'invalid_token', 'Your session has expired. Sign in again.');
    }
  };
}

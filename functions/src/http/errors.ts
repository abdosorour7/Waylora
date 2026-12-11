import type { Response } from 'express';

export type ErrorCode =
  | 'unauthenticated'
  | 'invalid_token'
  | 'bad_request'
  | 'payload_too_large'
  | 'invalid_request'
  | 'request_in_progress'
  | 'quota_exceeded'
  | 'capacity_reached'
  | 'model_rate_limited'
  | 'model_unavailable'
  | 'model_invalid_output'
  | 'not_found'
  | 'internal';

/** Stable error shape: the app maps `code` to a localized message. */
export function sendError(
  res: Response,
  status: number,
  code: ErrorCode,
  message: string,
  extra: { retryAfterSeconds?: number; details?: unknown } = {},
) {
  if (extra.retryAfterSeconds != null) res.set('Retry-After', String(extra.retryAfterSeconds));
  return res.status(status).json({ error: { code, message, ...extra } });
}

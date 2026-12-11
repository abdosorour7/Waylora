import { ApiError } from '@google/genai';
import { describe, expect, it } from 'vitest';
import { GeminiProvider, toProviderError } from '../src/providers/geminiProvider.js';
import { ProviderError } from '../src/providers/llmProvider.js';

describe('GeminiProvider', () => {
  it('refuses to start without a key or model', () => {
    expect(() => new GeminiProvider({ apiKey: '', model: 'm' })).toThrow(ProviderError);
    expect(() => new GeminiProvider({ apiKey: 'k', model: '' })).toThrow(ProviderError);
  });
});

describe('toProviderError', () => {
  it.each([
    [429, 'rate_limited'],
    [401, 'misconfigured'],
    [403, 'misconfigured'],
    [500, 'unavailable'],
    [503, 'unavailable'],
  ])('maps HTTP %i to %s', (status, kind) => {
    expect(toProviderError(new ApiError({ message: 'x', status })).kind).toBe(kind);
  });

  it('maps an abort timeout to timeout', () => {
    const error = new DOMException('timed out', 'TimeoutError');
    expect(toProviderError(error).kind).toBe('timeout');
  });

  it('maps unknown errors to unavailable', () => {
    expect(toProviderError(new Error('boom')).kind).toBe('unavailable');
  });
});

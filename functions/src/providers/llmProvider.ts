/** Provider-neutral contract between the chat service and a model API. */

export interface LlmMessage {
  role: 'user' | 'assistant';
  text: string;
}

export interface LlmRequest {
  system: string;
  messages: LlmMessage[];
  /** Ask the provider for a single JSON object. */
  json?: boolean;
}

export interface LlmUsage {
  inputTokens?: number;
  outputTokens?: number;
}

export interface LlmResult {
  text: string;
  usage?: LlmUsage;
}

export interface LlmProvider {
  readonly name: string;
  generate(request: LlmRequest): Promise<LlmResult>;
}

export type ProviderErrorKind =
  | 'rate_limited'
  | 'unavailable'
  | 'timeout'
  | 'empty_response'
  | 'invalid_output'
  | 'misconfigured';

/** A provider failure translated into something the API layer can map to HTTP. */
export class ProviderError extends Error {
  constructor(
    readonly kind: ProviderErrorKind,
    message: string,
    readonly retryAfterSeconds?: number,
  ) {
    super(message);
    this.name = 'ProviderError';
  }
}

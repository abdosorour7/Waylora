import type { LlmProvider, LlmRequest, LlmResult } from './llmProvider.js';

/**
 * Deterministic provider for tests and keyless local demos. It records every
 * request so tests can assert on what would have been sent to the model.
 */
export class FakeProvider implements LlmProvider {
  readonly name = 'fake';
  readonly calls: LlmRequest[] = [];

  constructor(private readonly respond: (request: LlmRequest) => Promise<LlmResult> | LlmResult = defaultReply) {}

  async generate(request: LlmRequest): Promise<LlmResult> {
    this.calls.push(request);
    return this.respond(request);
  }
}

function defaultReply(request: LlmRequest): LlmResult {
  const last = request.messages.at(-1)?.text ?? '';
  return { text: `[fake] ${last.slice(0, 200)}`, usage: { inputTokens: 0, outputTokens: 0 } };
}

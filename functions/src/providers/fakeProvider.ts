import type { LlmProvider, LlmRequest, LlmResult } from './llmProvider.js';

/**
 * Deterministic provider for tests and keyless local demos. It records every
 * request so tests can assert on what would have been sent to the model.
 */
export class FakeProvider implements LlmProvider {
  readonly name = 'fake';
  readonly calls: LlmRequest[] = [];

  constructor(private readonly respond: (request: LlmRequest, call: number) => Promise<LlmResult> | LlmResult = defaultReply) {}

  async generate(request: LlmRequest): Promise<LlmResult> {
    // Copy so later mutation by the caller (repair turns) doesn't change the record.
    const snapshot = { ...request, messages: [...request.messages] };
    this.calls.push(snapshot);
    return this.respond(snapshot, this.calls.length);
  }
}

/** Echoes the user's message as a plain answer in the JSON contract. */
function defaultReply(request: LlmRequest): LlmResult {
  const last = request.messages.at(-1)?.text ?? '';
  const text = `[fake] ${last.slice(0, 200)}`;
  return {
    text: request.json ? JSON.stringify({ intent: 'answer', reply: text, preferenceUpdates: {}, summary: null }) : text,
    usage: { inputTokens: 0, outputTokens: 0 },
  };
}

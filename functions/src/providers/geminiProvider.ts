import { ApiError, GoogleGenAI } from '@google/genai';
import {
  ProviderError,
  type LlmProvider,
  type LlmRequest,
  type LlmResult,
} from './llmProvider.js';

export interface GeminiOptions {
  apiKey: string;
  model: string;
  timeoutMs?: number;
  maxOutputTokens?: number;
}

export class GeminiProvider implements LlmProvider {
  readonly name = 'gemini';
  private readonly client: GoogleGenAI;
  private readonly timeoutMs: number;

  constructor(private readonly options: GeminiOptions) {
    if (!options.apiKey) throw new ProviderError('misconfigured', 'AI_API_KEY is not set');
    if (!options.model) throw new ProviderError('misconfigured', 'AI_MODEL is not set');
    this.client = new GoogleGenAI({ apiKey: options.apiKey });
    this.timeoutMs = options.timeoutMs ?? 25_000;
  }

  async generate(request: LlmRequest): Promise<LlmResult> {
    try {
      const response = await this.client.models.generateContent({
        model: this.options.model,
        contents: request.messages.map((m) => ({
          role: m.role === 'assistant' ? 'model' : 'user',
          parts: [{ text: m.text }],
        })),
        config: {
          systemInstruction: request.system,
          temperature: 0.4,
          maxOutputTokens: this.options.maxOutputTokens ?? 4096,
          ...(request.json ? { responseMimeType: 'application/json' } : {}),
          abortSignal: AbortSignal.timeout(this.timeoutMs),
        },
      });
      const text = response.text?.trim();
      if (!text) throw new ProviderError('empty_response', 'Model returned no text');
      return {
        text,
        usage: {
          inputTokens: response.usageMetadata?.promptTokenCount,
          outputTokens: response.usageMetadata?.candidatesTokenCount,
        },
      };
    } catch (error) {
      throw toProviderError(error);
    }
  }
}

export function toProviderError(error: unknown): ProviderError {
  if (error instanceof ProviderError) return error;
  if (error instanceof ApiError) {
    if (error.status === 429) return new ProviderError('rate_limited', 'Model rate limit reached', 60);
    if (error.status === 401 || error.status === 403) {
      return new ProviderError('misconfigured', 'Model API rejected the key');
    }
    return new ProviderError('unavailable', `Model API error ${error.status}`);
  }
  if (error instanceof Error && (error.name === 'TimeoutError' || error.name === 'AbortError')) {
    return new ProviderError('timeout', 'Model request timed out');
  }
  return new ProviderError('unavailable', 'Model request failed');
}

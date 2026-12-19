// Pin the two free-tier eligible models. Clients and environment variables
// cannot override model IDs or supply arbitrary provider endpoints.
const geminiModel = 'gemini-3.5-flash-lite';
const groqModel = 'openai/gpt-oss-120b';

const nonempty = (s) => typeof s === 'string' && s.trim().length > 0;

export function parseChat(body) {
  if (!body || typeof body !== 'object') return null;
  const { messages, jsonMode = false, temperature = 0.7, maxTokens = 600 } = body;
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > 15 ||
      messages.at(-1)?.role !== 'user' || typeof jsonMode !== 'boolean' ||
      !Number.isFinite(temperature) || temperature < 0 || temperature > 2 ||
      !Number.isInteger(maxTokens) || maxTokens < 1 || maxTokens > 2000) {
    return null;
  }
  const clean = [];
  for (const message of messages) {
    const { role, content } = message ?? {};
    if (!['user', 'assistant', 'system'].includes(role) ||
        (role === 'system' && clean.length !== 0) ||
        !nonempty(content) || content.length > 8000) return null;
    clean.push({ role, content: content.trim() });
  }
  return { messages: clean, jsonMode, temperature, maxTokens };
}

// The app's structured mode requests a transcript-based speaking assessment.
// Only pass validated fields through. Pronunciation requires audio evidence.
function validatedReply(text, jsonMode) {
  if (!nonempty(text)) return null;
  if (!jsonMode) return text.trim();
  let value;
  try {
    value = JSON.parse(text);
  } catch {
    return null;
  }
  const { fluency, lexical, grammar, strength, feedback } = value ?? {};
  const band = (n) => Number.isFinite(n) && n >= 0 && n <= 9 && Number.isInteger(n * 2);
  if (![fluency, lexical, grammar].every(band) || !nonempty(strength) ||
      !Array.isArray(feedback) || feedback.length < 1 || feedback.length > 4 ||
      !feedback.every(nonempty)) return null;
  return JSON.stringify({ fluency, lexical, grammar, strength, feedback });
}

function geminiRequest(key, chat) {
  const system = chat.messages.find((m) => m.role === 'system');
  const turns = chat.messages.filter((m) => m.role !== 'system');
  // The examiner may have asked the first question. Retain it as context
  // for the candidate's first user turn without inventing a user message.
  const opening = turns[0].role === 'assistant' ? turns.shift().content : null;
  const contents = turns.map(({ role, content }) => ({
    role: role === 'assistant' ? 'model' : 'user',
    parts: [{ text: content }],
  }));
  if (opening) contents[0].parts.unshift({ text: 'Previous examiner question: ' + opening });
  return {
    url: 'https://generativelanguage.googleapis.com/v1beta/models/' + geminiModel + ':generateContent',
    headers: { 'x-goog-api-key': key },
    body: {
      ...(system && { systemInstruction: { parts: [{ text: system.content }] } }),
      contents,
      generationConfig: {
        temperature: chat.temperature,
        maxOutputTokens: Math.max(512, chat.maxTokens),
        ...(chat.jsonMode && { responseMimeType: 'application/json' }),
      },
    },
  };
}

function groqRequest(key, chat) {
  return {
    url: 'https://api.groq.com/openai/v1/chat/completions',
    headers: { Authorization: 'Bearer ' + key },
    body: {
      model: groqModel,
      messages: chat.messages,
      temperature: chat.temperature,
      reasoning_effort: 'low',
      // Groq counts reasoning tokens against the completion budget.
      max_completion_tokens: chat.maxTokens + 512,
      ...(chat.jsonMode && { response_format: { type: 'json_object' } }),
    },
  };
}

function extract(data, name) {
  if (name === 'gemini') {
    const first = data?.candidates?.[0];
    if (data?.promptFeedback?.blockReason ||
        ['SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'RECITATION', 'SPII'].includes(first?.finishReason)) {
      return { blocked: true };
    }
    const parts = first?.content?.parts;
    if (first?.finishReason !== 'STOP' || !Array.isArray(parts)) return {};
    const text = parts.filter((p) => !p?.thought && nonempty(p?.text)).map((p) => p.text).join('');
    return { text };
  }
  const first = data?.choices?.[0];
  if (first?.finish_reason !== 'stop') return {};
  return { text: first.message?.content };
}

function cooldownMs(header) {
  const seconds = Number(header);
  if (seconds > 0) return Math.min(seconds, 86400) * 1000;
  const until = Date.parse(header);
  return until > Date.now() ? Math.min(until - Date.now(), 86400000) : 60000;
}

export function createAI({
  geminiKey, groqKey, request = fetch, retry = true, timeoutMs = 15000,
  report = (name, status) => console.warn('AI request failed', name, status),
}) {
  const providers = [
    { name: 'gemini', key: geminiKey, build: geminiRequest },
    { name: 'groq', key: groqKey, build: groqRequest },
  ].filter((p) => nonempty(p.key));

  async function send(provider, chat) {
    const { url, headers, body } = provider.build(provider.key, chat);
    const signal = AbortSignal.timeout(timeoutMs);
    try {
      const response = await request(url, {
        method: 'POST',
        headers: { ...headers, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
        redirect: 'error',
        signal,
      });
      if (!response.ok) {
        if (response.status === 429) {
          provider.resumeAt = Date.now() + cooldownMs(response.headers.get('retry-after'));
        }
        await response.body?.cancel();
        return { status: response.status, transient: response.status >= 500 };
      }
      const data = await response.json();
      const { text, blocked } = extract(data, provider.name);
      if (blocked) return { status: 'blocked' };
      const reply = validatedReply(text, chat.jsonMode);
      return reply ? { reply } : { status: 'invalid_response' };
    } catch (error) {
      if (signal.aborted || error.name === 'TimeoutError') return { status: 'timeout' };
      if (error instanceof SyntaxError) return { status: 'invalid_response' };
      return { status: 'transport', transient: true };
    }
  }

  return async function complete(chat) {
    // Two providers and at most one extra attempt across both. A timeout
    // falls through immediately, keeping total upstream time under 46s.
    let canRetry = retry;
    for (const provider of providers) {
      if (provider.resumeAt > Date.now()) continue;
      let result = await send(provider, chat);
      if (result.transient && canRetry) {
        canRetry = false;
        await new Promise((resolve) => setTimeout(resolve, 250));
        result = await send(provider, chat);
      }
      if (result.reply) return { reply: result.reply, provider: provider.name };
      report(provider.name, result.status);
      if (result.status === 'blocked') break;
    }
    const now = Date.now();
    if (providers.length && providers.every((p) => p.resumeAt > now)) {
      const waitMs = Math.min(...providers.map((p) => p.resumeAt)) - now;
      return { code: 'quota', retryAfter: Math.ceil(waitMs / 1000) };
    }
    return { code: 'provider_unavailable' };
  };
}

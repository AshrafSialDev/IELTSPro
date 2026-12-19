import { test } from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createApp } from './server.js';

const prompt = { messages: [{ role: 'user', content: 'Practice' }] };
const gemini = (text) => Response.json({
  candidates: [{ finishReason: 'STOP', content: { parts: [
    { text: 'hidden reasoning', thought: true }, { text },
  ] } }],
});
const groq = (content) => Response.json({
  choices: [{ finish_reason: 'stop', message: { content } }],
});
const quota = () => new Response('', { status: 429, headers: { 'Retry-After': '90' } });

async function setup(t, responses = [], overrides = {}) {
  const calls = [];
  const errors = [];
  const app = createApp({
    geminiKey: 'primary-test-only',
    groqKey: 'fallback-test-only',
    request: async (url, options) => {
      calls.push({ url, ...options, body: JSON.parse(options.body) });
      return responses.shift()(options);
    },
    report: (...args) => errors.push(args),
    ...overrides,
  });
  const server = app.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.close();
    server.closeAllConnections();
  });
  const base = 'http://127.0.0.1:' + server.address().port;
  const chat = async (body = prompt, headers = {}) => {
    const response = await fetch(base + '/api/chat', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...headers },
      body: typeof body === 'string' ? body : JSON.stringify(body),
    });
    return { status: response.status, headers: response.headers, json: await response.json() };
  };
  return { base, chat, calls, errors };
}

test('health exposes configuration only and costs no requests', async (t) => {
  const { base, calls } = await setup(t);
  const response = await fetch(base + '/api/health');
  assert.deepEqual(await response.json(), { ok: true, geminiConfigured: true, groqConfigured: true });
  assert.equal(calls.length, 0);
});

test('optional app secret is checked before AI', async (t) => {
  const { chat, calls } = await setup(t, [() => gemini('accepted')], { secret: 'local-test' });
  assert.equal((await chat()).status, 401);
  assert.equal((await chat(prompt, { 'x-app-secret': 'local-test' })).status, 200);
  assert.equal(calls.length, 1);
});

test('invalid input and oversized JSON never leave the backend', async (t) => {
  const { chat, calls } = await setup(t);
  for (const body of ['{', {}, { messages: [] }, { ...prompt, jsonMode: 'yes' },
    { ...prompt, maxTokens: -1 }, { ...prompt, temperature: 'fast' },
    { messages: [{ role: 'user', content: {} }] },
    { messages: [{ role: 'assistant', content: 'hello' }] },
    { messages: Array(16).fill(prompt.messages[0]) }]) {
    assert.equal((await chat(body)).status, 400);
  }
  assert.equal((await chat({ text: 'x'.repeat(33000) })).status, 413);
  assert.equal(calls.length, 0);
});

test('Gemini is primary, maps examiner history and returns only final text', async (t) => {
  const { chat, calls } = await setup(t, [() => gemini('answer')]);
  const response = await chat({ model: 'other', messages: [
    { role: 'system', content: 'instructions' },
    { role: 'assistant', content: 'question' },
    { role: 'user', content: 'first' },
    { role: 'assistant', content: 'second' },
    { role: 'user', content: 'third' },
  ] });
  assert.deepEqual(response.json, { reply: 'answer', provider: 'gemini' });
  assert.equal(calls.length, 1);
  const [call] = calls;
  assert.match(call.url, /gemini-3\.5-flash-lite:generateContent$/);
  assert.equal(call.headers['x-goog-api-key'], 'primary-test-only');
  assert.equal(call.body.systemInstruction.parts[0].text, 'instructions');
  assert.match(call.body.contents[0].parts[0].text, /question/);
  assert.deepEqual(call.body.contents.map((c) => c.role), ['user', 'model', 'user']);
  assert.equal(call.redirect, 'error');
});

test('Gemini quota falls back to Groq and pauses Gemini on subsequent requests', async (t) => {
  const { chat, calls } = await setup(t, [quota, () => groq('first'), () => groq('second')]);
  assert.deepEqual((await chat()).json, { reply: 'first', provider: 'groq' });
  assert.equal((await chat()).json.reply, 'second');
  assert.equal(calls.length, 3);
  assert.equal(calls[1].headers.Authorization, 'Bearer fallback-test-only');
  assert.equal(calls[1].body.model, 'openai/gpt-oss-120b');
  assert.deepEqual(calls[1].body.messages, prompt.messages);
});

test('all providers exhausted returns Retry-After and no invented reply', async (t) => {
  const { chat, calls } = await setup(t, [quota, quota]);
  const response = await chat();
  assert.equal(response.status, 429);
  assert.equal(response.json.code, 'quota');
  assert.ok(Number(response.headers.get('retry-after')) > 0);
  assert.equal((await chat()).status, 429);
  assert.equal(calls.length, 2);
});

test('an aborted primary falls through immediately', async (t) => {
  const pending = ({ signal }) => new Promise((resolve, reject) => {
    signal.addEventListener('abort', () => reject(signal.reason));
  });
  const { chat, calls, errors } = await setup(t, [pending, () => groq('fallback')], { timeoutMs: 25 });
  assert.equal((await chat()).json.reply, 'fallback');
  assert.equal(calls.length, 2);
  assert.deepEqual(errors, [['gemini', 'timeout']]);
});

test('only one transient retry across both providers', async (t) => {
  const unavailable = () => new Response('', { status: 503 });
  const { chat, calls } = await setup(t, [unavailable, unavailable, unavailable]);
  assert.equal((await chat()).status, 503);
  assert.equal(calls.length, 3);
});

test('upstream credentials, errors and invalid replies do not leak', async (t) => {
  const { chat, errors } = await setup(t, [
    () => new Response('private failure details', { status: 401 }),
    () => new Response('not JSON'),
  ]);
  const response = await chat();
  assert.equal(response.status, 503);
  assert.equal(response.json.code, 'provider_unavailable');
  assert.equal(response.json.reply, undefined);
  assert.doesNotMatch(JSON.stringify(response.json), /private|test-only/);
  assert.deepEqual(errors, [['gemini', 401], ['groq', 'invalid_response']]);
});

test('invalid structured bands trigger fallback, unsupported fields are removed', async (t) => {
  const score = { fluency: 6, lexical: 6.5, grammar: 7, strength: 'test', feedback: ['test'] };
  const { chat, calls } = await setup(t, [
    () => gemini(JSON.stringify({ ...score, grammar: 11 })),
    () => groq(JSON.stringify({ ...score, pronunciation: 7 })),
  ]);
  const response = await chat({ ...prompt, jsonMode: true });
  assert.deepEqual(JSON.parse(response.json.reply), score);
  assert.equal(calls[0].body.generationConfig.responseMimeType, 'application/json');
  assert.equal(calls[1].body.response_format.type, 'json_object');
});

test('no configured provider returns explicit error, local rate limit still applies', async (t) => {
  const { chat, calls } = await setup(t, [], { geminiKey: '', groqKey: '' });
  for (let i = 0; i < 30; i++) assert.equal((await chat()).status, 503);
  assert.equal((await chat()).json.code, 'rate_limit');
  assert.equal(calls.length, 0);
});

test('a safety block stops the chain', async (t) => {
  const { chat, calls } = await setup(t, [
    () => Response.json({ promptFeedback: { blockReason: 'SAFETY' } }),
  ]);
  assert.equal((await chat()).status, 503);
  assert.equal(calls.length, 1);
});

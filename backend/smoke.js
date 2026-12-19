// Explicitly opt into a single remote generation. No arguments = health only.
import { once } from 'node:events';
import { createApp, runtimeConfig } from './server.js';

const target = process.argv[2] ?? 'health';
if (!['health', 'gemini', 'groq'].includes(target)) {
  throw new Error('Choose health, gemini or groq.');
}
const config = runtimeConfig();
if (target === 'gemini') delete config.groqKey;
if (target === 'groq') delete config.geminiKey;
const server = createApp({ ...config, retry: false }).listen(0, '127.0.0.1');
try {
  await once(server, 'listening');
  const base = 'http://127.0.0.1:' + server.address().port;
  const health = await fetch(base + '/api/health');
  const { ok, geminiConfigured, groqConfigured } = await health.json();
  console.log('Health', health.status, { ok, geminiConfigured, groqConfigured });
  if (!health.ok || !ok) process.exitCode = 1;
  if (target !== 'health' && ok) {
    const response = await fetch(base + '/api/chat', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-app-secret': config.secret },
      body: JSON.stringify({
        messages: [{ role: 'user', content: 'Give one synonym for happy. Just one word.' }],
        maxTokens: 32,
      }),
      signal: AbortSignal.timeout(20000),
    });
    const { provider, reply, code } = await response.json();
    const valid = response.ok && provider === target && /[a-z]{2,}/i.test(reply ?? '');
    console.log(target, response.status, code ?? 'reply', { valid, length: reply?.length ?? 0 });
    if (!valid) process.exitCode = 1;
  }
} catch {
  console.error('Smoke request failed.');
  process.exitCode = 1;
} finally {
  server.close();
  server.closeAllConnections();
}

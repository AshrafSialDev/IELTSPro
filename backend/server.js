import { fileURLToPath, pathToFileURL } from 'node:url';
import dotenv from 'dotenv';
import express from 'express';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import { createAI, parseChat } from './ai.js';

export function runtimeConfig() {
  dotenv.config({ path: fileURLToPath(new URL('.env', import.meta.url)) });
  return {
    geminiKey: process.env.GEMINI_API_KEY?.trim(),
    groqKey: process.env.GROQ_API_KEY?.trim(),
    secret: process.env.APP_SECRET || '',
  };
}

export function createApp(config) {
  const app = express();
  const complete = createAI(config);
  app.use(helmet());
  app.use(express.json({ limit: '32kb' }));

  app.get('/', (req, res) => res.json({ service: 'ieltspro-backend', ok: true }));
  app.get('/api/health', (req, res) => {
    res.set('Cache-Control', 'no-store').json({
      ok: true,
      geminiConfigured: !!config.geminiKey,
      groqConfigured: !!config.groqKey,
    });
  });

  const limit = rateLimit({
    windowMs: 60000,
    max: 30,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    message: { code: 'rate_limit', error: 'Too many requests. Try again in a minute.' },
  });

  app.post('/api/chat', limit, async (req, res, next) => {
    if (config.secret && req.get('x-app-secret') !== config.secret) {
      return res.status(401).json({ code: 'unauthorized', error: 'Unauthorized.' });
    }
    const chat = parseChat(req.body);
    if (!chat) return res.status(400).json({ code: 'bad_request', error: 'Invalid chat request.' });
    try {
      const result = await complete(chat);
      if (result.reply) return res.json(result);
      if (result.retryAfter) res.set('Retry-After', String(result.retryAfter));
      return res.status(result.code === 'quota' ? 429 : 503).json({
        code: result.code,
        error: 'AI services are temporarily unavailable. Please try again later.',
      });
    } catch (error) {
      return next(error);
    }
  });

  app.use((req, res) => res.status(404).json({ error: 'Not found.' }));
  app.use((error, req, res, next) => {
    // Express parsing errors can include the raw request body.
    const status = [400, 413, 415].includes(error.status) ? error.status : 500;
    res.status(status).json({ error: status === 500 ? 'Server error.' : 'Invalid request.' });
  });
  return app;
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  const config = runtimeConfig();
  const port = Number(process.env.PORT || 3000);
  const host = process.env.HOST || '127.0.0.1';
  const server = createApp(config).listen(port, host, () => {
    console.log('IELTSPro listening on port', server.address().port);
    if (!config.geminiKey && !config.groqKey) console.warn('No AI provider configured.');
  });
}

// Vercel imports the Express app as a serverless function.
export default createApp(runtimeConfig());

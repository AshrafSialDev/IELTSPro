# IELTSPro AI server

The Flutter client calls this Node server. Only the server holds the provider credentials. By default it binds to 127.0.0.1 on port 3000. The server reads `.env` from this directory even when started from the repository root. Existing environment variables take precedence.

## Setup

Use a supported Node.js release with built-in fetch (the project requires Node 18 or later). In PowerShell, run these commands from the project root.

```powershell
Set-Location D:\IELTSPro_App\backend
npm.cmd ci
npm.cmd test
npm.cmd start
```

Keep an existing `.env` in place. For a fresh installation only, copy `.env.example` to `.env`, then set GEMINI_API_KEY and GROQ_API_KEY there. Either provider can work alone. A nonempty APP_SECRET requires the same value in the client's x-app-secret header on POST /api/chat. This optional check cannot establish user identity. Never distribute provider credentials to clients.

Only use keys from accounts on the free plans. Model IDs are fixed to [Gemini 3.5 Flash-Lite](https://ai.google.dev/gemini-api/docs/pricing#gemini-3.5-flash-lite) and [Groq openai/gpt-oss-120b](https://console.groq.com/docs/rate-limits). The previous GROQ_MODEL override is ignored. The server cannot infer a project's billing plan from its key. Check the account plans before sending requests. This server does not enable billing, call paid tools or look for additional models.

## Connect a physical phone

With USB debugging enabled, run `adb reverse tcp:3000 tcp:3000` and use `http://127.0.0.1:3000` for the development server in the debug app. Reapply the tunnel after reconnecting the phone. Check with `adb reverse --list`. Without this tunnel the phone's loopback address points to the phone itself.

For trusted LAN testing, stop the server and set `$env:HOST = '0.0.0.0'` in the PowerShell session before running `npm.cmd start`. Use the PC's Wi-Fi IPv4 address from `ipconfig`, for example `http://192.168.1.20:3000`. Both devices need the same reachable network and Windows Firewall must allow Node on that private network. Open the base URL followed by `/api/health` in the phone browser to check reachability. Use HTTPS for production. Do not expose a development listener publicly.

## Server and provider checks

From a second PowerShell window in backend, check the already running server with `Invoke-RestMethod http://127.0.0.1:3000/api/health`. A healthy response indicates that the process is reachable. It reports only key presence, and cannot verify remote service availability or billing.

The following checks each start an independent loopback server on a temporary port and close it on completion. The first is local only. The last two make one real generation request each using a short nonpersonal prompt, with fallback and retry disabled. Run those only after verifying each account's free plan. Output includes status and reply length without content or credentials.

```powershell
npm.cmd run smoke -- health
npm.cmd run smoke -- gemini
npm.cmd run smoke -- groq
```

## HTTP contract

- GET /api/health returns ok, geminiConfigured and groqConfigured.
- POST /api/chat accepts a JSON object with messages and optional jsonMode (boolean), temperature (0–2), maxTokens (1–2000). Send 1–15 messages containing role and content, at most 8,000 characters per message and 32 KB per request. Optional system instructions must be first. The conversation ends with a user turn.
- Successful replies contain reply and provider. For speaking scores, set jsonMode to true. The reply string contains a JSON object with fluency, lexical and grammar (0–9 in half steps), strength and 1–4 feedback strings. The endpoint does not assign pronunciation scores from text.
- Gemini receives the request first. If a provider is unavailable, exhausted or returns invalid output, the next configured provider may receive that same conversation. A Gemini safety block ends the request. One transient retry is allowed across both providers. Each attempt times out after 15 seconds. Upstream 429s pause requests to that provider according to Retry-After, defaulting to 60 seconds. Cooldowns and IP limits are per server process.
- An invalid request yields HTTP 400, a missing or mismatched app secret yields 401, and oversized bodies yield 413. Local throttling (30 requests per minute per IP) returns 429 with code rate_limit. Exhausted providers return 429 with code quota and Retry-After. Other provider failures return 503 with code provider_unavailable. Diagnostic logs contain only the provider name and a status or failure category.

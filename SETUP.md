# IELTSPro — Setup in Android Studio

**Practice. Speak. Improve.** — a speaking-first IELTS practice app.

## What you got

- `lib/` — the complete app source (models, data, services, screens, widgets)
- `assets/images/` — the pictures for Picture Description (keep this folder
  next to `pubspec.yaml`; it is registered in the pubspec assets section)
- `pubspec.yaml` — with all dependencies already listed
- `AndroidManifest.xml` — with the microphone permission already added
- `test/` — unit tests (all passing)

## Setup (3 steps)

### 1. Create the project
In Android Studio: **File → New → New Flutter Project → Flutter Application**
- Project name: `IELTSPro` (or anything — the code uses package name `ielts_pro`;
  if Android Studio generates a different package name, either rename it to
  `ielts_pro` when creating the project, or find-replace `ielts_pro` in the
  `lib/` and `test/` files with your package name.)

### 2. Copy the files
- Delete the generated `lib/` folder → copy this `lib/` in its place.
- Replace `pubspec.yaml` with this one.
- Replace `android/app/src/main/AndroidManifest.xml` with this one.
- (Optional) copy `test/widget_test.dart` over the generated test.

### 3. Get packages and run
```bash
flutter pub get
flutter analyze   # should report: No issues found!
flutter test      # should report: All tests passed!
```
Then **Run → Run 'main.dart'** on your Android phone.

## Features

1. **Q&A Practice** — a random IELTS-style question appears (12 topics, 60
   questions). Tap *Listen* to hear it read aloud (device TTS), *Start
   Answering* to record your answer, then replay / delete / re-record / save.
2. **Speaking Challenge** — pick a cue card (18 topics), choose 1 / 2 / 5
   minutes, get 30s prep, then speak against the countdown with a live
   transcript. When time ends you get: overall %, **estimated IELTS band**,
   Fluency / Vocabulary / Grammar / Pronunciation scores, word count,
   transcript, filler words, repeated words, and suggestions.
3. **My Progress** — totals, averages, best scores, a band-score trend
   chart, recent sessions (stored on-device).
4. **Settings** — light/dark mode, TTS speech rate & pitch, daily practice
   reminder, mic permission info, clear progress, about.
5. **Rapid Fire** — a 60-second round: answer as many questions as you can,
   with a personal best score.
6. **Saved questions** — bookmark questions in Q&A Practice to revisit later.
7. **Share my score** — share a branded score card image from any speaking
   result (e.g. to WhatsApp).
8. **Bottom tabs** — Home / Progress / Settings navigation.

## Important notes

- **Scoring modes.** Default is real AI scoring (`AiSpeakingAnalysisService`)
  via your backend server (Groq). If the server is unreachable or no URL is
  configured, scoring automatically falls back to the clearly-labeled demo
  analyzer (`MockSpeakingAnalysisService`). The result screen shows an
  "AI analysis" badge for AI scores and the demo banner for demo scores.

## AI scoring & the AI Speaking Partner

Both are powered by **your own backend server**, which talks to the Groq API.
The Groq key lives only on the server (environment variable) — it is never
in the app's code, never in git, and never in the APK. The app knows only the
backend's URL, set once in `lib/core/app_config.dart` — nothing is entered
in the app's Settings screen.

If the server is unreachable (or no URL is set), scoring automatically falls
back to the labeled demo analyzer — the app never crashes and never shows a
fake AI score.

### Run everything locally on Windows (no Render needed)

**1. Start the backend** (Command Prompt or PowerShell):

```bat
cd backend
npm install
```

Create a file named exactly `.env` inside the `backend` folder with this
one line (replace with your real key — never share it):

```
GROQ_API_KEY=gsk_your_key_here
```

`.env` is gitignored, so the key can never be committed by accident. Then:

```bat
node server.js
```

You should see it listening on port 3000. Check it in your browser:
`http://localhost:3000/api/health` → `{"ok":true,"groqConfigured":true}`.
Keep this window open — the server must keep running while you test.

**2. Point the app at your PC.** Find your PC's Wi-Fi IP address:

```bat
ipconfig
```

Look for "IPv4 Address" (e.g. `192.168.1.10`). In
`lib/core/app_config.dart`, set:

```dart
static const String backendUrl = 'http://192.168.1.10:3000';
```

(Use your real IP. If you test on an Android *emulator* instead of a real
phone, keep the default `http://10.0.2.2:3000`.) Your phone and PC must be
on the same Wi-Fi. If Windows asks, allow Node.js through the firewall.

**3. Run the app:**

```bat
flutter pub get
flutter run
```

AI scoring and the AI Speaking Partner now use Groq through your local
server — no keys typed anywhere in the app.

### Production (later)

Deploy `backend/` to Render/Railway/etc. per `backend/README.md`, set
`GROQ_API_KEY` in the host's **Environment** settings (the one and only
place the key is pasted), then put the public server URL in
`lib/core/app_config.dart` before building the release APK.

Because the AI features need the internet, the app requests the INTERNET
permission; everything else still works fully offline.

New Home card: **AI Speaking Partner** — a live voice/text conversation
with an AI examiner. Finish any time for an AI band score of the chat.
- **Speech recognition** uses the phone's built-in recognizer (free, needs
  internet on most devices). If unavailable, the app still records and offers
  a labeled demo transcript so you can test the result screen.
- Test on a **real phone** — the emulator can't do mic/TTS properly.
- First `flutter run` / APK build downloads Gradle (~130 MB); that's normal.

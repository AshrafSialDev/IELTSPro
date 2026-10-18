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

- **The analysis is a clearly-labeled demo** (`MockSpeakingAnalysisService`).
  Scores come from transparent heuristics, not a real AI — the UI says so.
  To plug in a real AI later: write one class implementing
  `SpeakingAnalysisService` and swap it in `lib/core/service_locator.dart`.
  Same pattern for speech-to-text (`SttService`).
- **Speech recognition** uses the phone's built-in recognizer (free, needs
  internet on most devices). If unavailable, the app still records and offers
  a labeled demo transcript so you can test the result screen.
- Test on a **real phone** — the emulator can't do mic/TTS properly.
- First `flutter run` / APK build downloads Gradle (~130 MB); that's normal.

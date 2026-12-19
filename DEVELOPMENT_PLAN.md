# IELTSPro Version 1.0 Development Plan

Incremental roadmap for upgrading the existing IELTSPro application. Preserve its application identity, package name, working source, user data, authentication, and existing `backend/.env` credentials. Use only free-tier Gemini and Groq services; never commit or push without explicit permission. Do not fabricate AI results. Phase 3 and later require approval after Phase 2 review.

## Phase 1 — Project audit

- [x] Review existing Flutter source, backend, dependencies, assets, navigation, authentication, AI/API services, permissions, audio, local storage, and tests.
- [x] Record verified findings and baseline checks.
- [x] Preserve existing app/package identity and `.env`; confirm env loading without printing values.
- [ ] Close remaining audit gaps: inspect all route flows, storage migrations, backend validation/error handling, and every test suite.
- [ ] Record remaining verified security, incomplete-feature, and hardcoded-data findings as they are confirmed.

## Phase 2 — Core stability

- [x] Fix home dashboard horizontal overflow.
- [x] Remove unused imports found by analysis in the footer widget test.
- [x] Run analyzer, tests, backend checks, and Android debug build.
- [ ] Resolve any remaining Phase 2 findings from test/build output: startup, dependencies, Android permissions, assets, navigation, layouts, microphone/STT, audio, exceptions, and loading/error states.
- [ ] After changes, format modified Dart source and rerun required checks.

## Phase 3 — Backend and AI integration

- [ ] Gemini primary and Groq fallback using currently supported free-tier models only.
- [ ] Keep keys server-side; centralize provider selection and structured responses.
- [ ] Validate requests; add bounded timeout/retry, quota/rate-limit handling, and health checks.
- [ ] Never switch automatically to paid models.
- [ ] Show exact offline message: “No internet connection. Please check your internet connection and try again.”
- [ ] Show exact unstable-network message: “Your internet connection is unstable. Please check your connection and retry.”
- [ ] Preserve progress during temporary network failure.

## Phase 4 — IELTS Speaking

- [ ] Implement authentic Parts 1, 2, and 3, examiner interaction, voice, recording, STT/TTS, cue cards, timers, contextual follow-ups, transcripts, estimated band scores, and detailed feedback.
- [ ] Apply official assessment criteria; disclose limitations and never infer pronunciation from text alone.

## Phase 5 — IELTS Writing

- [ ] Support Academic and General Training Task 1 and Task 2, including chart/map/process prompts and letters.
- [ ] Add editor, word count, timer, AI evaluation, corrections, vocabulary suggestions, sample answers, estimates, and history.
- [ ] Follow official criteria and task weightings.

## Phase 6 — IELTS Reading

- [ ] Support Academic and General passages, authentic question formats, timer, navigation, answer validation/explanations, raw score, estimated conversion, and history.
- [ ] Validate generated questions and answer keys.

## Phase 7 — IELTS Listening

- [ ] Implement four-part structure, playback, authentic question formats, timed exercises, submission, post-submit transcripts/explanations, raw and estimated scores, and history.
- [ ] Respect mock playback restrictions and use legally available free audio or suitable free TTS.

## Phase 8 — AI Tutor and Mock Test

- [ ] Build contextual text/voice tutoring for grammar, vocabulary, all modules, and personalized recommendations.
- [ ] Build a complete four-module mock with authentic structure/timers, session recovery, section reports, and overall estimated band.
- [ ] Clearly label AI estimates as unofficial.

## Phase 9 — Progress tracking and UI/UX

- [ ] Improve home/module dashboards, practice/mock histories, trends, strengths, weaknesses, recommendations, and settings using real user data.
- [ ] Improve responsive layouts, consistent visual system, and loading/empty/error states while retaining the existing interface where functional.

## Phase 10 — Final testing and release preparation

- [ ] Run Flutter analysis, unit/widget/integration tests where possible, backend tests, Android debug build, security review, API failure and offline tests, regression tests, and performance review.
- [ ] Prepare the existing app for Version 1.0 without publishing or pushing.

## Confirmed audit findings and baseline

- Existing Flutter application is at the repository root; backend is in `backend/`. No replacement project is needed.
- `backend/server.js` currently loads dotenv and reads `GROQ_API_KEY`, `GROQ_MODEL`, `PORT`, and optional `APP_SECRET`; it does not yet integrate Gemini. Provider behavior is intentionally unchanged in this phase.
- Both `GROQ_API_KEY` and `GEMINI_API_KEY` were confirmed present in dotenv environment without exposing values; `backend/.gitignore` ignores `.env`.
- Baseline `flutter analyze` reported two unused imports in `test/home_footer_test.dart`.
- Baseline `flutter test` failed two home footer tests because a header row overflowed by 15 px at 360 px width in `lib/screens/home_screen.dart`.
- Initial combined backend command used `npm` and hit PowerShell execution policy; use `npm.cmd` for this Windows workspace.
- Android debug build started with Kotlin Gradle Plugin compatibility warnings; completion must be recorded from a successful build result.

## Verification record

Update this section after each phase with exact commands, exit status, test counts, build outcome, changed files, and limitations. Never report a check as passed unless it completed successfully.

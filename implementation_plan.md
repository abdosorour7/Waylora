# Waylora — AI Tourism Chat Implementation Plan

> Implementation plan for the AI Chat & Trip Planning role. Decisions agreed on 2026-12-10 are recorded in section 0; the rest of the document follows from them.

## 0. Agreed Decisions (2026-12-10)

| Topic | Decision |
|---|---|
| Backend hosting | Firebase Cloud Functions (2nd gen, TypeScript) in the existing Firebase project. Requires the Blaze plan. |
| Model provider | Gemini, behind a replaceable `LlmProvider` interface. |
| Pilot destination | Cairo and Giza only. |
| Budget coverage | Activity tickets + estimated local transportation. No accommodation, no flights. |
| Place data for the backend | A static, curated JSON dataset bundled with the functions. |
| Conversation storage | On the device only (Hive). No cross-device sync in the first release. |
| Saved trips | On the device only (Hive), like conversations. |
| Backend state | Stateless for conversation content. The server keeps only per-user quota counters and a short-lived `requestId` response cache in Firestore. |

## 1. Goal and Responsibilities

Build a tourism assistant that understands Arabic and English questions, collects travel preferences, and produces a daily itinerary that users can edit and save.

Your core responsibilities are conversation logic, connecting the model to tourism data, generating and editing itineraries, defining the API contract, and evaluating response quality. Coordinate the Flutter interface, backend deployment, and data permissions with the team members responsible for those areas.

## 2. Current Project State

- The app uses Flutter with GetX for state management and routing.
- Firebase Auth handles sign-in, and Firestore stores the Visit List (`users/{uid}/visit_list`).
- Dio is available for HTTP requests, and Hive provides local storage (`AttractionModel` is already a Hive type).
- Attraction data lives under `lib/features/attractions/`, with details under `lib/features/attraction_details/`.
  - Live places come from the Geoapify Places API. Geoapify `place_id` values are opaque hashes and are not stable enough to use as dataset keys.
  - A mock data source holds Cairo places with stable slug IDs (`egyptian_museum`, `coptic_museum`, …).
  - Curated ticket prices live in `assets/data/ticket_prices.json`, keyed by the same slugs, with `aliases` used to match Geoapify places by name.
- Place data is **not** stored in Firestore.
- Maps, location, and routing components live under `lib/features/map/`.
- Routes are registered in `lib/main.dart`.
- The root `firebase.json` defines Hosting only; `firebase_emulator/` configures the Firestore emulator and mirrors the published rules. No Cloud Functions exist yet.
- Some attraction model fields have default values. Do not treat those defaults as verified prices or opening hours.

## 3. MVP Scope

### Included

- Tourism conversations that retain session context (context is held by the app and sent with each request).
- Answers about places based on the curated dataset, with identifiable sources.
- Collect destination, duration or dates, traveler count, budget and currency, interests, and travel pace.
- Clarify whether the budget is per person or for the group. The budget covers activities and estimated local transportation only.
- Ask about missing information instead of assuming it.
- Generate a daily itinerary and support requests such as “reduce walking” or “replace this place.”
- Save plans on the device, open attraction details, and add selected places to the Visit List through an explicit user action.
- Clear UI states for loading, connectivity failures, expired authentication, and model usage limits.

### Excluded from the First Release

- Hotel or flight booking, accommodation costs, payments, and booking availability confirmation.
- Live prices or weather without a connected data source.
- Syncing conversations or saved trips across devices.
- Model training, fine-tuning, or a vector database before there is a demonstrated need.
- Multiple agents or voice support.

Cities other than Cairo and Giza are out of scope until data coverage for them is verified.

## 4. Proposed Architecture

```text
Flutter Chat UI + GetX Controller
        |                \
        |                 Hive: sessions, messages, preferences, trip drafts, saved trips
        |
  Chat Repository (Dio) — sends message + bounded context
        | Firebase ID token
        v
Cloud Function (HTTPS, Express): authenticate / validate / quota / requestId cache
        |
  Tourism context from bundled dataset (Cairo + Giza)
        |
  LlmProvider interface → GeminiProvider
        |
  Schema + itinerary validation (server-side arithmetic)
        |
  Response (reply + structured data); cache by (uid, requestId)
```

The backend is a TypeScript HTTPS Cloud Function (2nd gen) in `functions/`, deployed to the existing Firebase project. Cloud Functions require the Blaze plan; set a budget alert in Google Cloud before deploying. A free model API tier does not imply free function or Firestore usage.

Gemini is the starting provider behind a replaceable interface. Confirm the model name, limits, data-use policy, and Arabic quality during Week 1; do not hardcode a model version in Flutter.

Server settings: `AI_PROVIDER`, `AI_MODEL` (plain parameters), and `AI_API_KEY` (a Cloud Functions secret, via `defineSecret`). Include a `functions/.env.example` containing variable names only. Keep the model key on the server; only the function URL is configured in Flutter.

## 5. Conversation Flow

1. Verify the Firebase ID token and derive `uid` from it.
2. Validate the request body (lengths, context size, preference fields) and check the user's quota.
3. If `(uid, requestId)` already has a cached response, return it without calling the model.
4. Classify the request as a tourism question, trip creation, trip modification, or an out-of-scope request.
5. Merge preferences found in the message into the `preferences` the app sent, preserving earlier values unless the user corrects them.
6. If essential information is missing, return a short clarification question.
7. Retrieve a limited set of places and their details from the bundled dataset.
8. Send the model the instructions, the bounded message window and summary, the preferences, the current trip draft (for edits), and the supporting place data.
9. Validate the output schema, place IDs, schedule, number of days, and budget.
10. If the output format is invalid, attempt one repair, then return a clear error if validation still fails.
11. Cache the response under `(uid, requestId)` and return conversational text, updated preferences, and structured data. The app persists them in Hive.

Allow greetings, thanks, and contextual follow-up messages. Briefly redirect unrelated requests to the assistant's tourism scope.

Because the app owns the conversation, the server must treat the context it receives (history, summary, preferences, trip draft) as untrusted input: validate its shape and size, and never let it override system instructions.

## 6. Data and Planning Reliability

- The backend dataset is a curated JSON file in `functions/src/data/places.cairo.json`, covering Cairo and Giza.
- Dataset IDs are the same slugs used by the app's mock data and `assets/data/ticket_prices.json` (for example `egyptian_museum`, `giza_pyramids`). Keep the two in step; a shared generation script is a later improvement.
- The app resolves a dataset ID to attraction details by slug, falling back to the existing alias matching for Geoapify places.
- Each place records `source`, `retrievedAt`, and a `verificationStatus` of `verified`, `estimated`, or `unknown` for prices and opening hours.
- `isOpenNow` does not establish whether a place will be open on the travel date. Use opening hours for that day when available; otherwise mark them as unconfirmed.
- Validate budget calculations in server code rather than relying on the model's arithmetic.
- Keep unknown costs as `null`, not zero. Do not claim an itinerary fits the budget when expenses remain unaccounted for.
- Allow time for visits, transportation, and breaks. Group nearby places into the same day.
- Treat travel times as estimates. Straight-line distance must not be presented as a verified road distance.
- Treat source content, user messages, and app-supplied context as untrusted input. They must not override system instructions or trigger arbitrary tools.

## 7. API Contract

One endpoint. It requires a valid Firebase ID token in `Authorization: Bearer <token>`; user identity comes from the token, never from the body.

| Endpoint | Purpose |
|---|---|
| `POST /v1/chat` | Send a message with its context; answer, clarify, or create/update a trip draft |

Sessions, message history, and saved trips are managed by the app in Hive, so there are no session or trip endpoints.

Example request:

```json
{
  "requestId": "client-generated-uuid",
  "locale": "en",
  "message": "I want a three-day trip in Cairo",
  "context": {
    "summary": null,
    "recentMessages": [
      { "role": "user", "text": "Hi" },
      { "role": "assistant", "text": "Hello! Where would you like to go?" }
    ],
    "preferences": {},
    "tripDraft": null
  }
}
```

Example response:

```json
{
  "requestId": "client-generated-uuid",
  "reply": "What is your budget, and is it per person or for the group?",
  "action": "ask_preferences",
  "missingFields": ["budget", "budgetScope", "travelers"],
  "preferences": { "destination": "cairo", "durationDays": 3 },
  "summary": "User wants a three-day trip in Cairo.",
  "tripDraft": null,
  "sources": []
}
```

Supported `action` values: `answer`, `ask_preferences`, `trip_created`, `trip_updated`, and `out_of_scope`. The response also carries `tripChange` (`{ changedDays, reason }`) after an edit, otherwise `null`.

Required before a trip is planned: `destination`, `durationDays`, `travelers`, `visitorType` (`foreigner` or `egyptian`, because ticket prices differ about tenfold), `budget`, `currency`, `budgetScope`. Optional: `startDate`, `interests`, `pace`, `limitWalking`.

The structured itinerary includes `id`, `version`, `destination`, `durationDays`, `startDate`, `travelers`, `visitorType`, `budget`, `days`, `costSummary`, `assumptions`, and `sources`. Each activity includes `placeId`, `startTime`, `durationMinutes`, `note`, `travelMinutes`, `travelMode`, `distanceKm`, `estimatedCost`, `currency`, and `verificationStatus`. The exact shape is `functions/src/schemas/trip.ts`; real examples live in `test/features/ai_chat/fixtures/`.

How a trip is built: the model proposes only places, start times and durations (as JSON). The server checks place ids, day count and duplicates, recalculates travel between stops (straight-line distance × 1.3; walk under 1 km unless `limitWalking`), moves overlapping stops later, rejects days ending after 22:00, and computes every cost. Edits replace only the days the model returns, so other days cannot change by accident. Invalid output gets one repair attempt with the errors listed; a second failure returns `503 model_invalid_output`.

Limits (initial values, tune after measuring): `message` ≤ 2,000 characters; `recentMessages` ≤ 12 items of ≤ 2,000 characters each; `summary` ≤ 1,000 characters; `tripDraft` ≤ 40,000 characters and must match the trip schema.

`requestId` prevents duplicate model calls on retries: the server caches the response for 24 hours under `(uid, requestId)`. Trip edits send the current `tripDraft`, and the response increments its `version`; because only one device holds the draft, no server-side version conflict check is needed. Handle `400`, `401`, `413`, `422`, `429`, and `503` with understandable messages and retry timing where available.

## 8. File Structure

```text
lib/features/ai_chat/
  data/models/                # ChatMessage, ChatSession, TripPreferences, TripPlan (stored as JSON strings)
  data/datasources/           # AI backend HTTP client, Hive local store
  data/repositories/          # ChatRepository, TripRepository
  presentation/bindings/      # AIChatBinding
  presentation/controllers/   # AIChatController
  presentation/screens/       # ChatScreen, TripPlanScreen
  presentation/widgets/       # MessageBubble, TripCard, PreferenceChips
  presentation/ai_chat_routes.dart

functions/
  src/index.ts                # HTTPS function export, params and secrets
  src/app.ts                  # Express app: POST /v1/chat (validation → cache → quota → model)
  src/http/                   # shared error response shape
  src/middleware/             # Firebase ID token auth
  src/providers/              # LlmProvider interface, GeminiProvider, fake provider for tests
  src/services/               # chat, tourism context, quota, requestId cache (trip validation in Week 3)
  src/schemas/                # request and structured output schemas (zod)
  src/data/                   # places.cairo.json
  tests/
  .env.example

test/features/ai_chat/
```

Register routes in `lib/main.dart` and add a clear chat entry point consistent with existing navigation. Reuse `AppTheme`, GetX, and Dio. Keep data parsing separate from widgets. Chat data is stored in Hive as JSON strings (boxes `ai_chat_meta`, `ai_chat_messages`, `ai_saved_trips`), so no type adapters or code generation are needed.

## 9. Storage and Access Control

On the device (Hive), per signed-in user:

- Chat sessions: metadata, preferences, summary, and current trip draft.
- Messages, stored separately from session metadata.
- Saved trips.
- Clear the user's chat and trip boxes on sign-out so another account on the same device cannot read them.

On the server (Firestore, Admin SDK only):

```text
ai_quota/{uid}                  # daily request and token counters
ai_request_cache/{uid_requestId} # cached response, expiresAt (TTL policy, 24h)
```

- Firestore rules deny all client reads and writes to `ai_quota` and `ai_request_cache`.
- The Admin SDK bypasses rules, so every function path scopes reads and writes to the token's `uid`.
- Send a bounded message window and summary to the model rather than the full history.
- Require sign-in for the first release and show guests a sign-in prompt.
- Keep existing Visit List permissions independent and use the existing repository to add places.
- Enforce message length limits, per-user quotas, and a provider-wide usage cap.
- Do not log tokens, keys, or conversation text by default. Define a retention policy for the request cache before a public launch.

## 10. Implementation Phases and Deliverables

Initial estimate: four working weeks, subject to experience and data availability.

| Phase | Work | Completion Criteria |
|---|---|---|
| Week 1 — Foundation | Functions project, auth middleware, request validation, quota, requestId cache, Gemini adapter, Cairo/Giza dataset, Arabic evaluation set | An authenticated request returns a model response without exposing the key; unauthenticated requests get `401` |
| *Week 1 status* | *Done: functions project, auth, validation, quota, requestId cache, Gemini adapter, dataset (6 places, checked against the app's data by tests), 36 passing tests. Remaining: Arabic evaluation set, a live Gemini check with a real key, Blaze + deployment.* | |
| *Weeks 2–3 status* | *Done: structured JSON output with one repair, preference merging and missing-field questions, server-side itinerary building and pricing, day edits, Flutter chat/trip/saved-trips screens, Hive storage wiped on sign-out or account change, details and Visit List links, Home entry button. Tests: 71 backend, 40 Flutter. Not yet checked on a device or against the live model.* | |
| Week 2 — Conversation and integration | Flutter chat, GetX controller, Hive persistence, preference collection, answer sources | A multi-turn conversation asks for missing details and retains previous information |
| Week 3 — Trip planning | Itinerary schema, validators, edits, saving in Hive, attraction details, and Visit List integration | Create a trip, modify one day, save it, and reopen it |
| Week 4 — Verification and handoff | Quality, auth, and error tests; quota tuning; setup documentation; demo | Meet acceptance criteria and deliver a runnable implementation |
| *Week 4 status* | *Done: app-wide daily cap (`AI_GLOBAL_DAILY_LIMIT`, 503 `capacity_reached`), usage logs with latency and tokens and no user content, Firestore emulator tests for quota and request cache (7), the 30-scenario set with an automatic runner and report (`npm run eval`), saved-trip and new-conversation widget tests, API/setup/demo docs. Tests: 80 backend + 7 emulator, 94 Flutter. Waiting on a Gemini key and Blaze: running the evaluation (27/30 target), choosing the model and limits from its latency/token numbers, deployment, and a device demo.* | |

## 11. Testing and Acceptance Criteria

### Automated Tests

- Parse structured responses and reject invalid fields or place IDs.
- Check activity overlap, day counts, budget arithmetic, currencies, and unknown expenses.
- Collect preferences across multiple messages and correct an earlier value without losing other preferences.
- Reject missing or invalid tokens; reject oversized or malformed context.
- Ensure a repeated `requestId` from the same user does not call the model again, and the same `requestId` from another user is not served from the first user's cache.
- Simulate timeouts, `429` responses, and malformed model output.
- Add widget tests for sending, loading, errors, itinerary rendering, and Arabic RTL layout.
- Test that Hive chat data is cleared on sign-out.

### Scenario Evaluation

Prepare 30 Arabic and English scenarios covering place questions, incomplete requests, complete trips, insufficient budgets, day edits, reduced walking, unknown data, unrelated requests, and attempts to override system instructions (including through a tampered `context`).

Acceptance targets:

- Every place in test itineraries has a valid dataset ID.
- Every accepted itinerary passes schema, arithmetic, and scheduling checks.
- Unknown prices or opening hours are never presented as confirmed facts.
- Editing one day preserves other days unless the change affects them, with the reason explained.
- No cached response is served across users.
- At least 27 of 30 scenarios pass a written rubric for understanding, instruction adherence, and source grounding; all auth and key-protection tests pass.

During implementation, run `flutter analyze`, `flutter test`, and `npm test` in `functions/`. Measure latency and token usage with Gemini before setting a performance target. Keep live-model evaluations separate from regular tests, which use a fake provider.

## 12. Team Dependencies and Open Items

- Backend/Firebase owner: upgrade to Blaze, budget alert, `AI_API_KEY` secret, deployment, Firestore TTL policy on `ai_request_cache`.
- Data owner: Cairo/Giza place list, prices and opening hours with sources, and permission to use the data.
- Flutter/UI owner: chat entry point, conversation and itinerary card designs, and RTL support.
- Still open: the exact daily quota per user, and the Gemini model name after the Week 1 evaluation.
- Contract fixtures: `UPDATE_FIXTURES=1 npm test` in `functions/` regenerates `test/features/ai_chat/fixtures/`; the backend test fails if they drift from the server's real output, and the Flutter tests parse them.

## 13. Delivery Checklist

- [x] API documentation, schemas, and request/response examples (`functions/README.md`, fixtures).
- [x] Cloud Functions backend with a replaceable provider and no secrets in Git.
- [x] Chat interface integrated into the app.
- [ ] Trip creation, editing, saving, and reopening on the device (covered by widget tests; not yet run on a device against the deployed backend).
- [x] Links to attraction details and Visit List integration.
- [x] Clear data sources and verification statuses.
- [ ] Tests and a scenario evaluation report (tests done; the report needs one `npm run eval` with a real key).
- [x] README for local setup, Firebase configuration, and model configuration.
- [ ] Demo: incomplete request → collect preferences → itinerary → edit → save → open a place (script in `README.md`; needs the deployed backend).

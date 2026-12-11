# Waylora AI backend (Cloud Functions)

One HTTPS function, `ai`, serving `POST /v1/chat` for the in-app trip assistant (any city in Egypt; verified prices for the curated Cairo and Giza places). The model (Gemini) only proposes text, preferences and which places to visit; this server validates everything, builds the itinerary, and computes travel and costs. The design and decisions are in `../implementation_plan.md`.

## Setup

Requires Node.js 22+ (the repo's portable copy lives in `.tooling/node`, which is git-ignored).

```powershell
cd functions
npm install
npm test          # unit + HTTP tests with a fake model, no network or Java needed
npm run typecheck
npm run build     # compiles to lib/
```

| Command | What it does | Needs |
|---|---|---|
| `npm test` | All tests with a fake model | nothing |
| `npm run test:emulator` | Quota and request-cache tests against the Firestore emulator (transactions, concurrency, TTL field) | Java 21+, Firebase CLI |
| `npm run eval` | 30 live scenarios against the real model; writes `eval-results/<time>.md` | `AI_API_KEY`, `AI_MODEL` |

On Windows, if the emulator fails with `UnixDomainSockets.connect ... Invalid argument`, set `$env:JAVA_TOOL_OPTIONS="-Djdk.net.unixdomain.tmpdir=D:/jt"` (any short path) and retry. The test emulator uses port 8181 (`firebase.test.json`), so it doesn't clash with the app's emulator on 8080.

## Configuration

| Name | Kind | Default | Notes |
|---|---|---|---|
| `AI_PROVIDER` | param | `gemini` | `fake` for keyless demos (echoes messages) |
| `AI_MODEL` | param | none | Gemini model name; `gemini-3.1-flash-lite` (29/30 on the eval, 2026-12-10) |
| `AI_DAILY_LIMIT` | param | 50 | Model requests per user per UTC day |
| `AI_GLOBAL_DAILY_LIMIT` | param | 2000 | Model requests for the whole app per UTC day; a hard cost ceiling |
| `AI_API_KEY` | secret | | `firebase functions:secrets:set AI_API_KEY` |
| `OPENTRIPMAP_API_KEY` | param | empty | Adds OpenTripMap places (see Deploy on Vercel) |
| `GEOAPIFY_API_KEY` | param | empty | Fallback map source when OpenTripMap is not set; empty for both means curated places only |

Copy `.env.example` to `.env` for params. For the functions emulator, put the key in `functions/.secret.local`. Never commit either file.

Firestore (server-only; the app's security rules deny clients by default because no rule matches these collections):

| Collection | Purpose |
|---|---|
| `ai_quota/{uid}` | `{ day, count }` per user |
| `ai_usage/global` | `{ day, count }` for the whole app |
| `ai_request_cache/{uid}_{requestId}` | Idempotency: a repeated `requestId` returns the stored answer without another model call. TTL field `expiresAtTs` (24 h) |

## Deploy on Vercel (current, free)

Live at `https://waylora-ai.vercel.app` (Vercel project `waylora-ai`, region `fra1`). Same app as the Cloud Function; `src/vercel.ts` is the entry, `api/index.js` re-exports it, and `vercel.json` routes every path to it.

```powershell
cd functions
vercel login                       # once
vercel env add AI_API_KEY production --sensitive
vercel env add AI_MODEL production  # gemini-3.1-flash-lite
vercel deploy --prod
```

Optional env vars: `OPENTRIPMAP_API_KEY`, `GEOAPIFY_API_KEY`, `AI_DAILY_LIMIT`, `AI_GLOBAL_DAILY_LIMIT`, `FIREBASE_PROJECT_ID` (default `waylora-4a845`), and `FIREBASE_SERVICE_ACCOUNT`.

**Map places (`OPENTRIPMAP_API_KEY`, else `GEOAPIFY_API_KEY`):** the assistant plans in any city in Egypt. Before the model runs, the server guesses the city (a city named in the message, else the known destination, else Cairo), geocodes it within Egypt and loads its places; if the model then names another city, the server loads that one and asks the model once more (two calls on that turn). A city that is not found in Egypt is dropped and the user is asked again. Cairo and Giza are one destination: the 6 curated places plus up to 30 notable places around central Cairo and 10 around Giza; any other city gets up to 35 places within 12 km of its centre, and every stop of a trip must be in its destination (OpenTripMap `rate=3`, heritage sites first; Geoapify has no ranking and is only a fallback). They are cached 24 h per instance; places a curated place covers (`coversKm`: the Sphinx is inside the Pyramids ticket) and near-duplicate spellings are dropped. The model sees them as one-line entries with unknown price and hours, and trips list them in `unknownCostPlaceIds`. Ids are short and stable (`o_` + the lower-cased OpenTripMap xid, or `g_` + a hash of the Geoapify id); the trip's `places` array carries name, coordinates, `externalId` and `externalSource` so the app can show and save them. If the source fails, chat continues with the curated places and logs `places.source_failed`.

- **Without `FIREBASE_SERVICE_ACCOUNT`** (how it runs now): Firebase ID tokens are still verified against Google's public keys and the project id, so only signed-in users get answers. Quota and the request cache live in each server instance's memory, so limits are approximate and reset when Vercel recycles an instance, and revoked tokens are accepted until they expire (at most 1 h). Fine while the Gemini key is on the free tier, where overuse can only hit Google's rate limits, never a bill.
- **With it** (service account JSON from Firebase Console → Project settings → Service accounts, raw or base64): quota and the cache use the Firestore collections below and revocation is checked. Set this before moving the Gemini key to the paid tier.
- `package.json` pins `jwks-rsa` to 3.x (`overrides`): version 4 `require()`s an ESM-only `jose`, which Vercel's Node runtime refuses at startup.
- `GET /health` returns `{ "ok": true }` without touching Firebase.

## Deploy on Cloud Functions (needs Blaze)

1. Upgrade the Firebase project to Blaze and set a budget alert.
2. Set the secret and params above.
3. Add a Firestore TTL policy on `ai_request_cache.expiresAtTs`.
4. `firebase deploy --only functions:ai`
5. Put the function URL in the app's `env.json` as `AI_CHAT_BASE_URL` (see the root README).

The function runs in `europe-west1`, the closest region to Egypt, with at most 5 instances.

## API

```http
POST https://europe-west1-<project>.cloudfunctions.net/ai/v1/chat
Authorization: Bearer <Firebase ID token>
Content-Type: application/json
```

Request (only `requestId`, `locale` and `message` are required):

```json
{
  "requestId": "a UUID, reused when retrying the same message",
  "locale": "ar",
  "message": "عايز خطة يومين في القاهرة",
  "context": {
    "summary": "the summary the server returned last time, or null",
    "recentMessages": [{ "role": "user", "text": "…" }, { "role": "assistant", "text": "…" }],
    "preferences": { "destination": "cairo", "durationDays": 2 },
    "tripDraft": null
  }
}
```

The server keeps no conversation: the app sends `context` each time (≤ 12 recent messages, summary ≤ 1,000 characters, draft ≤ 40,000 characters and must match the trip schema). Everything in `context` is treated as untrusted data, never as instructions.

Response:

```json
{
  "requestId": "…",
  "reply": "text shown to the user",
  "action": "answer | ask_preferences | trip_created | trip_updated | out_of_scope",
  "missingFields": ["travelers", "budget"],
  "preferences": { "destination": "cairo", "durationDays": 2 },
  "summary": "…",
  "tripDraft": null,
  "tripChange": null,
  "sources": [{ "placeId": "egyptian_museum", "url": "…" }]
}
```

After an edit, `tripChange` is `{ "changedDays": [2], "reason": "…" }`. Complete examples generated from this code: `../test/features/ai_chat/fixtures/` (asking for preferences, a new trip, an edited trip). Schemas: `src/schemas/chat.ts` and `src/schemas/trip.ts`.

A trip is only planned once `destination`, `durationDays`, `travelers`, `visitorType`, `budget`, `currency` and `budgetScope` are known. Costs the dataset doesn't know are `null` (never 0), and `costSummary.fitsBudget` is `null` whenever an answer would be a guess.

### Errors

Always `{ "error": { "code", "message", "retryAfterSeconds?" } }`, with a `Retry-After` header when there is a wait. The app localizes by `code`.

| Status | Code | When |
|---|---|---|
| 400 | `bad_request` | Body is not JSON |
| 401 | `unauthenticated` / `invalid_token` | Missing, expired or revoked Firebase token (the app refreshes once and retries) |
| 404 | `not_found` | Unknown path |
| 409 | `request_in_progress` | The same `requestId` is still being answered |
| 413 | `payload_too_large` | Body over the size limit |
| 422 | `invalid_request` | Fails validation (field details in the message) |
| 429 | `quota_exceeded` | The user's daily limit; retry after UTC midnight |
| 503 | `capacity_reached` | The app-wide daily limit |
| 503 | `model_rate_limited` / `model_unavailable` | Gemini busy, timed out or down |
| 503 | `model_invalid_output` | The model failed the JSON contract twice |
| 500 | `internal` | Anything else (including missing configuration) |

A retry with the same `requestId` after a failure calls the model again; after a success it returns the stored answer without another call or quota charge.

## Logging

Each answered request logs `chat.completed` with `requestId`, `action`, `latencyMs`, `attempts` (2 means one repair) and token counts. Logs never contain message text, preferences or the user id; a test checks this. Use these numbers to tune the daily limits.

## Evaluation

`src/eval/scenarios.json` has 30 Arabic and English conversations: place questions, incomplete requests, complete trips, insufficient budgets, day edits, reduced walking, unknown data, unrelated requests and instruction-override attempts (one with a tampered `context`). `npm run eval` runs them against the configured model, carries context forward like the app, checks each reply automatically, and writes a report with rubric columns for a reviewer. `$env:EVAL_ONLY="qa-01,edit-02"` runs a subset. The plan's target is 27 of 30.

## Contract fixtures

`test/features/ai_chat/fixtures/*.json` (repo root) are real responses produced by this code and parsed by the Flutter tests. After changing the response shape, regenerate them:

```powershell
$env:UPDATE_FIXTURES=1; npm test; Remove-Item Env:UPDATE_FIXTURES
```

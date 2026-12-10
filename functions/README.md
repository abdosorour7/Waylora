# Waylora AI backend (Cloud Functions)

One HTTPS function, `ai`, serving `POST /v1/chat`. See `../implementation_plan.md` for the contract and design.

## Setup

Requires Node.js 22+ (the repo's portable copy lives in `.tooling/node`, which is git-ignored).

```powershell
cd functions
npm install
npm test          # unit + HTTP tests with a fake model, no network
npm run build     # compiles to lib/
```

## Configuration

| Name | Kind | Notes |
|---|---|---|
| `AI_PROVIDER` | param | `gemini` (default) or `fake` for keyless demos |
| `AI_MODEL` | param | Gemini model name; no default on purpose |
| `AI_DAILY_LIMIT` | param | Model requests per user per UTC day (default 50) |
| `AI_API_KEY` | secret | `firebase functions:secrets:set AI_API_KEY` |

Copy `.env.example` to `.env` for params. For the emulator, put the key in `functions/.secret.local`. Never commit either file.

## Deploy (backend owner)

1. Upgrade the Firebase project to Blaze and set a budget alert.
2. Set the secret and params above.
3. Add a Firestore TTL policy on `ai_request_cache.expiresAtTs`.
4. `firebase deploy --only functions:ai`

The function runs in `europe-west1`, the closest region to Egypt, with at most 5 instances.

## Calling it

```http
POST https://europe-west1-<project>.cloudfunctions.net/ai/v1/chat
Authorization: Bearer <Firebase ID token>
Content-Type: application/json

{ "requestId": "<uuid>", "locale": "ar", "message": "عايز أزور الأهرامات" }
```

Errors always look like `{ "error": { "code", "message", "retryAfterSeconds?" } }`; the app should localize by `code`.

## Contract fixtures

`test/features/ai_chat/fixtures/*.json` (repo root) are real responses produced by this code and parsed by the Flutter tests. After changing the response shape, regenerate them:

```powershell
$env:UPDATE_FIXTURES=1; npm test; Remove-Item Env:UPDATE_FIXTURES
```

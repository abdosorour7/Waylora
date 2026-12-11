# Waylora

A Flutter tourism app for Egypt (attractions in Cairo and Giza): browse attractions, see details and ticket prices, keep a Visit List, view places on a map, and plan trips anywhere in Egypt with an AI assistant.

## Run the app

```powershell
flutter pub get
flutter run --dart-define-from-file=env.json
```

`env.json` is git-ignored. Create it in the project root:

```json
{
  "GEOAPIFY_API_KEY": "",
  "AI_CHAT_BASE_URL": "https://waylora-ai.vercel.app"
}
```

- Without `GEOAPIFY_API_KEY` the attractions screens use built-in Cairo mock data.
- `AI_CHAT_BASE_URL` is the deployed backend (Vercel, see `functions/README.md`). Without it the assistant screen opens but says it isn't configured.
- Add `--dart-define=USE_FIRESTORE_EMULATOR=true` to use the local Firestore emulator (`firebase emulators:start --config firebase_emulator/firebase.json`).

## Trip assistant

Open it from the **Plan a trip** button on Home (sign-in required). The chat asks for missing details (days, travelers, foreigner or Egyptian, budget), builds a day-by-day plan with estimated travel and costs, edits single days, saves trips on the device, and links each stop to its details page and to My List. Conversations and saved trips are stored only on the device and are cleared on sign-out or when another account signs in.

- Flutter code: `lib/features/ai_chat/`
- Backend (Firebase Cloud Functions + Gemini): `functions/`; setup, API and deployment in [functions/README.md](functions/README.md)
- Design and decisions: [implementation_plan.md](implementation_plan.md)

## Tests

```powershell
flutter analyze
flutter test test/features
cd functions; npm test
```

`test/widget_test.dart` is the original Flutter template test and fails because it expects a counter app; it predates the features.

## Demo script (assistant)

1. Sign in, tap **Plan a trip**, send "عايز أعمل رحلة في القاهرة". The assistant asks what's missing; the chips show what it already knows.
2. Answer "يومين، احنا ٣ أشخاص مصريين" then "الميزانية ٣٠٠٠ جنيه للفرد". A trip card appears.
3. Open the plan: two days, travel between stops, ticket costs with Verified/Estimate/Unconfirmed badges, and the budget verdict.
4. Ask "خلي اليوم التاني أهدى". Only day 2 changes; the card shows "Changed: day 2".
5. Tap **Save trip**, go back, open **Saved trips** from the chat's top bar and reopen it.
6. Tap a place to open its details, or its "Add to My List" button.

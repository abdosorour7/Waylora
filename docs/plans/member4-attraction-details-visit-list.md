# Member 4 — Attraction Details, Opening Hours, Ticket Prices & Visit List

**Scope:** Attraction Details Screen, My Visit List Screen, opening hours, ticket prices, personalized visit list.
**Branch:** `feature/attraction-details-visit-list`, merged into `main` with a pull request, the same way as PR #1 and #2.

---

## 1. What already exists (from `main`, commit `daa292a`)

| Area | Status | Relevance to us |
|---|---|---|
| State management / DI | **GetX** (`GetxController`, `Bindings`, `GetPage`) | Use the same pattern |
| Folder layout | `lib/features/attractions/core/{data,presentation,theme,constants}` | Mirror it for our two features |
| `AttractionModel` | id, name, category, description, address, imageUrl, rating, reviewCount, lat/lng, distance, `isOpenNow`, `isIndoor` | We get this object on tap. It has **no** opening hours, ticket price, phone or website, and no `toMap`/`fromMap` |
| Places API | **Geoapify** `/v2/places` (key comes from `--dart-define-from-file=env.json`). With no key it **falls back to mock data** (`MockAttractionsDataSource`, Cairo sites) | We add a Geoapify **Place Details** call for the extra fields |
| Tap hooks | `HomeScreen` and `AttractionsDiscoveryScreen` already take `onAttractionTap: ValueChanged<AttractionModel>?` | Our entry point. Nothing is wired yet |
| Bottom nav | `WayloraBottomNav` has a **"My List"** tab at index 2. `onNavTap` is not wired | Our second entry point |
| Routing | `main.dart` has `GetMaterialApp` with one route, `/home` | We add our routes here |
| Firebase | Auth (email, Google, **anonymous guest**) and Firestore `users/{uid}` (`UserService`) | Visit list goes in `users/{uid}/visit_list` |
| Images | `cached_network_image` is already a dependency | Reuse |

> A guest is an **anonymous Firebase user**, so guests have a `uid` too. Their list works, but it is lost on sign-out (see §8).

---

## 2. Target architecture

```
lib/features/
├── attraction_details/
│   ├── data/
│   │   ├── models/
│   │   │   ├── attraction_details_model.dart   # extra fields: hours, phone, website, fee…
│   │   │   ├── opening_hours.dart              # parsed weekly schedule + isOpenAt(DateTime)
│   │   │   └── ticket_price.dart               # price tiers (EGP)
│   │   ├── datasources/
│   │   │   ├── place_details_remote_datasource.dart   # Geoapify /v2/place-details
│   │   │   ├── mock_place_details_datasource.dart     # details for the mock Cairo IDs
│   │   │   └── ticket_prices_local_datasource.dart    # reads assets/data/ticket_prices.json
│   │   ├── utils/opening_hours_parser.dart     # OSM "Mo-Fr 09:00-17:00" → OpeningHours
│   │   └── repositories/attraction_details_repository.dart
│   └── presentation/
│       ├── bindings/attraction_details_binding.dart
│       ├── controllers/attraction_details_controller.dart
│       ├── screens/attraction_details_screen.dart
│       └── widgets/
│           ├── details_hero_header.dart        # image, back, save, share
│           ├── details_info_section.dart       # rating, category, distance, address
│           ├── opening_hours_card.dart         # Open/Closed badge, today, weekly table
│           ├── ticket_prices_card.dart
│           └── details_action_bar.dart         # Add to list · Directions · Ask AI
└── visit_list/
    ├── data/
    │   ├── models/visit_list_item.dart         # attraction snapshot + visited/addedAt/note
    │   └── repositories/visit_list_repository.dart   # Firestore CRUD + stream
    └── presentation/
        ├── bindings/visit_list_binding.dart
        ├── controllers/visit_list_controller.dart    # permanent: used by cards & details
        ├── screens/my_visit_list_screen.dart
        └── widgets/
            ├── visit_list_tile.dart
            ├── visit_list_empty_state.dart
            └── visit_progress_header.dart      # "3 of 8 visited" + progress bar
```

---

## 3. Data design

### 3.1 Attraction details (Geoapify Place Details)
- Endpoint: `GET https://api.geoapify.com/v2/place-details?id={place_id}&features=details&lang=en&apiKey=…`
- Fields to read from `features[0].properties`: `opening_hours` (OSM string), `website`, `contact.phone`, `wiki_and_media` (image, wikipedia), `fee`, `description`, `datasource.raw.*` (fallback for `fee`, `charge`, `opening_hours`).
- **Strategy:** open the screen at once with the `AttractionModel` we were passed, then load details asynchronously. Show skeletons only in the hours, prices and contact sections.
- **Fallback chain:** no API key or a mock ID → `MockPlaceDetailsDataSource`. Network error → show the basic data plus a "Couldn't load more info — Retry" message.
- Cache details in memory (`Map<String, AttractionDetailsModel>`) so reopening a place doesn't call the API again.

### 3.2 Opening hours
- OSM `opening_hours` format, for example `Mo-Su 09:00-17:00`, `Sa-Th 08:00-17:00; Fr 09:00-12:00,13:30-17:00`, `24/7`, `Mo off`.
- Write a **small parser** for the common cases: day ranges, comma-separated days, several time ranges, `off`, `24/7`. If the parser can't handle a string, show the raw string and **no** open/closed badge.
- `OpeningHours` exposes `isOpenAt(DateTime)`, `todayRanges`, `nextChange` ("Closes at 5:00 PM" / "Opens tomorrow at 9:00 AM") and `weekly` (7 rows for the table).
- When real hours are known, they **replace** the list's `isOpenNow` (the Geoapify list hard-codes `true`).
- Use device local time. All target sites are in Cairo (UTC+2/+3); note this for later.

### 3.3 Ticket prices
No free places API returns ticket prices, so we use **curated data**:
- **Phase 1:** a bundled asset, `assets/data/ticket_prices.json`. It works offline and needs no Firestore rules.
- **Phase 2 (optional):** move it to a Firestore `ticket_prices` collection so the data can change without a release.

```json
{
  "egyptian_museum": {
    "aliases": ["the egyptian museum", "egyptian museum"],
    "currency": "EGP",
    "tiers": [
      {"label": "Foreigner — Adult", "price": 0},
      {"label": "Foreigner — Student", "price": 0},
      {"label": "Egyptian — Adult", "price": 0},
      {"label": "Egyptian — Student", "price": 0}
    ],
    "notes": "Photography ticket sold separately",
    "lastVerified": "YYYY-MM",
    "source": "official site URL"
  }
}
```
- **Lookup:** first by `id` (mock IDs), then by the normalized name against `aliases` (Geoapify IDs are long hashes).
- **Display:** tier table, then "Free entry" if OSM `fee=no`, then "Price not available — check on site". Always show "Last verified: …".
- The prices above are placeholders. **Fill in every price from official sources** (e.g. the Ministry of Tourism & Antiquities site) before the demo.

### 3.4 Visit list (Firestore)
`users/{uid}/visit_list/{attractionId}`
```
name, category, subtitleCategory, address, imageUrl,
latitude, longitude, rating,         // snapshot so the list renders with no API call
addedAt: Timestamp,
visited: bool, visitedAt: Timestamp?,
plannedDate: Timestamp?,             // optional "plan for" date
note: String?,                       // optional
order: int                           // for drag-to-reorder
```
- `VisitListRepository`: `watch(uid)` (snapshots stream), `add(attraction)`, `remove(id)`, `toggleVisited(id)`, `updateNote`, `reorder`.
- Firestore offline persistence is on by default on mobile, so add/remove works offline and syncs later.
- **Security rules:** published to `waylora-4a845` on 2026-12-05, nested in the team's `users/{uid}` block. Only the owner can read or write; documents must have the known fields, `visitedAt` must be set exactly when `visited` is true, and `addedAt` can't change. The published text is mirrored in `firebase_emulator/firestore.rules`.
- `VisitListController` is registered with **`permanent: true`** after login. It keeps the live list in an `RxMap<String, VisitListItem>`, so `isSaved(id)` is O(1) for the bookmark icons on the details screen, the cards and the map.

---

## 4. Screens

### 4.1 Attraction Details Screen (`/attraction-details`, `arguments: AttractionModel`)
1. **Hero header:** collapsing `SliverAppBar` with the image (`CachedNetworkImage` and the existing placeholder style), back, **save/bookmark toggle**, share.
2. **Title block:** name, category chip, ★ rating (review count), distance, **Open / Closed badge**.
3. **About:** description with "Read more", and a Wikipedia link if one exists.
4. **Opening Hours card:** today's hours and next change. Expands to the weekly table with today highlighted.
5. **Ticket Prices card:** tiers, notes and last-verified date, or the fallback text.
6. **Info:** address (tap to copy), phone (tap to call), website (tap to open), using `url_launcher`.
7. **Bottom action bar:** `Add to My List` / `Saved ✓` · `Directions` · `Ask AI Guide`.
   - Directions: calls Member 5's map route when it exists. Until then, open `geo:`/Google Maps with `url_launcher`.
   - Ask AI Guide: opens Member 6's chat route with the attraction as context. Hidden until that route exists.
- States: loading skeletons, error + retry, and "partial data" (basic info always shows).

### 4.2 My Visit List Screen (`/visit-list`, bottom nav "My List")
- Header: "My Visit List" and a progress card ("3 of 8 visited" with a bar).
- Segmented tabs: **To Visit** | **Visited**.
- Tile: thumbnail, name, category, distance, Open/Closed if known, and a **checkbox to mark visited**.
- Swipe to delete with an **Undo** snackbar. Tap opens Details. Long-press drag reorders (To Visit tab).
- Sort menu: My order · Distance · Recently added.
- Empty state with a CTA: "Explore attractions" (opens Discovery).
- Guest banner: "Sign in to keep your list across devices".

---

## 5. Integration points (coordinate before editing shared files)

| Shared file | Change | Owner to confirm with |
|---|---|---|
| `lib/main.dart` | Add `GetPage`s for `/attraction-details` and `/visit-list`. Put `VisitListController` (permanent) in an initial binding | Member 1 / team |
| `home_screen.dart`, `attractions_discovery_screen.dart` | Default `onAttractionTap` → `Get.toNamed('/attraction-details', arguments: place)` | Member 3 |
| `waylora_bottom_nav.dart` / home `onNavTap` | Index 2 → `/visit-list`. Agree on **one shared nav shell** for all tabs | Member 3 (+ Members 5, 1) |
| `recommended_card.dart`, `nearby_attraction_tile.dart` | Optional small bookmark icon bound to `VisitListController.isSaved` | Member 3 |
| `attraction_model.dart` | Add `toMap()` / `fromMap()` (additive only) | Member 3 |
| Map (Member 5) | Expose `Get.toNamed('/map', arguments: attraction)` for Directions; the map can show saved places | Member 5 |
| AI chat (Member 6) | `Get.toNamed('/ai-chat', arguments: attraction)` | Member 6 |
| Strings (Member 2) | Write every UI string as a `.tr` key (GetX translations). Use `EdgeInsetsDirectional` / `AlignmentDirectional` so RTL works | Member 2 |

---

## 6. Implementation phases

**Phase 0 — Setup**
- [x] Create the branch. Add `url_launcher` to `pubspec.yaml`.
- [x] Register `assets/data/ticket_prices.json` (Phase 4).
- [ ] Agree with the team on the route names and nav shell in §5.

**Phase 1 — Details screen with existing data (no new API)** ✅ Verified
- [x] `AttractionDetailsScreen` + widgets, built only from the passed `AttractionModel`.
- [x] Route + binding. Wire `onAttractionTap` from Home and Discovery.
- ✅ Done when: tapping any card on Home or Discovery opens a polished details page (mock data works with no API key).

**Phase 2 — Visit list** ✅ Verified
- [x] `VisitListItem` model with `toMap/fromMap` (kept inside `VisitListItem`, so Member 3's `AttractionModel` is unchanged).
- [x] `VisitListRepository` (Firestore) + permanent `VisitListController`.
- [x] Save toggle on Details. `MyVisitListScreen` with tabs, mark-visited, swipe-delete + undo, empty state.
- [x] Polish: compact rows, sliding tab switcher, animated mark visited/not visited with Undo.
- [x] Bottom nav "My List" → `/visit-list`.
- [x] Firestore rules in production: published 2026-12-05 (ruleset `0d98f843`, previous `636a2a7a` kept for rollback). Checked with 11 allow/deny cases against the emulator first.
- ✅ Done when: save → appears in list → mark visited → moves to the Visited tab. Works for email and guest users and survives an app restart.

**Phase 3 — Opening hours** ✅ Verified
- [x] `OpeningHoursParser` + `OpeningHours` model (**unit tests first**).
- [x] Place Details datasource + mock details for the 6 mock sites + repository with cache.
- [x] `OpeningHoursCard` (badge, today, weekly table). Override `isOpenNow`.
- ✅ Done when: the correct Open/Closed badge and weekly hours show for mock data and for real Geoapify places that have `opening_hours`.

**Phase 4 — Ticket prices** ✅ Verified
- [x] `ticket_prices.json` for the main Cairo/Giza sites (from official sources): Egyptian Museum and Giza Plateau from egymonuments.gov.eg, Khan el-Khalili as free. Citadel, Coptic Museum and Al-Azhar Park are left out until an official price is found.
- [x] Local datasource + id/alias lookup + `TicketPricesCard` + OSM `fee` fallback.
- ✅ Done when: the main sites show their price tiers and others show a sensible fallback.

**Phase 5 — Polish & integration**
- [x] Contact actions (call, website, copy address) and share (system share sheet with a Google Maps link). Directions opens Google Maps. *Ask AI hook left out: that screen does not exist yet.*
- [x] Sort in the list (recent, name, nearest, top rated) with a place count. Guest banner (Phase 2). *Drag-to-reorder left out: it needs a new field in the Firestore rule and clashes with sorting. Bookmark icons on cards left out: the cards are Member 3's files.*
- [x] All texts use `.tr` keys; RTL checked by widget tests. Skeleton while the list loads; error and retry states for hours (Phase 3). *Arabic translations wait for the app's Translations setup (Member 2).*
- [x] Tests (§7), `flutter analyze` clean. PR still to open.

---

## 7. Testing
- **Unit:** `OpeningHoursParser` (ranges, wrap-around days like `Sa-Th`, split ranges, `off`, `24/7`, garbage input). `isOpenAt` / `nextChange` at boundaries. Ticket price lookup (id, alias, miss). `VisitListItem` and `AttractionModel` map round-trip.
- **Controller:** `VisitListController` with a fake repository (add, remove, toggle, tab filtering, undo).
- **Widget:** Details screen with a mock attraction (sections render, save toggle). Visit list empty and filled states.
- **Manual on emulator:** guest user, email user, no API key (mock), with API key, offline, Arabic/RTL.

---

## 8. Open questions for the team
1. ~~**Firestore rules:** who owns them?~~ Resolved: access granted by Sondos; the visit_list rule is published and mirrored in `firebase_emulator/firestore.rules`.
2. **Guests:** keep the anonymous list as it is, or block saving and prompt to sign in? (Suggestion: allow it, with a banner.)
3. **Ticket prices:** OK with curated JSON for the demo? Who fills in the numbers?
4. **Nav shell:** one `MainShell` with `IndexedStack` for Home / Map / My List / Journal / Profile, or separate routes? This affects Members 1, 3 and 5.
5. **Flutter version:** `pubspec` requires Dart `^3.13.5`, which needs Flutter ≥ 3.50, and that version requires AGP ≥ 9.1.1. Everyone should use the same Flutter version. The AGP bump in `android/settings.gradle.kts` belongs in its own small PR, not in this feature branch.

---

## 9. Verification log

| Date | Phase | Verified | Checks | Commit |
|---|---|---|---|---|
| 2026-12-05 | Phase 1 — Details screen | Tapping a Home/Discovery card opens the details page; collapse header, copy address, and Get directions (opens Google Maps) work. Manually tested by the user on the emulator (guest login). | `flutter analyze`: 0 errors, 0 warnings (only the project-wide `material.dart` deprecation infos) | `b397387` |
| 2026-12-05 | Phase 2 — Visit list | Save from details, list with progress, sliding tabs, mark visited / not visited with in-row confirmation, swipe remove, Undo, guest banner; data survives restart. Manually tested by the user against the local Firestore emulator (guest login). Production Firestore rule still pending with the project owner. | `flutter analyze`: 0 errors, 0 warnings (only `material.dart` deprecation infos); `flutter test test/features`: 35 passed | `9f41348` |
| 2026-12-05 | Phase 3 — Opening hours | Hours card shows live status (e.g. "Closed · Opens at 9:00 AM") and the weekly table with today highlighted; title chip follows real hours. Checked on the emulator with sample data. | Same run as Phase 2 (parser/status/repository tests included in the 35) | `9f41348` |
| 2026-12-05 | Phase 4 — Ticket prices + production rules | Details screen shows official price tiers, add-ons, notes and Source link (Egyptian Museum, Giza), Free entry (Khan el-Khalili) and the unknown-price fallback (Citadel); visit_list Firestore rule published to `waylora-4a845`. Manually tested by the user on the emulator. | `flutter analyze`: 0 errors, 0 warnings on the feature folders; `flutter test test/features`: 42 passed; rules: 11/11 allow/deny cases passed on the emulator | `7fac381` |
| 2026-12-05 | Phase 5 — Polish | Phone and website rows (tap to call / open), Share button with name, address and maps link, My List sort menu with place count, loading skeleton, RTL layouts. Manually tested by the user on the emulator. | `flutter analyze`: clean on the feature folders; `flutter test test/features`: 50 passed | `36309f3` |

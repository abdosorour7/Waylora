import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/ai_chat/presentation/screens/chat_screen.dart';
import 'package:waylora/features/ai_chat/presentation/screens/trip_plan_screen.dart';

import 'ai_chat_controller_test.dart' show Harness;
import 'fakes.dart';

/// Week 3 acceptance: create a trip, save it, and reopen it from Saved trips;
/// plus starting over from the chat screen.
void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  Future<void> pumpFrames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<Harness> pumpApp(
    WidgetTester tester, {
    required String initialRoute,
    List<Object> replies = const [],
  }) async {
    final h = Harness(replies);
    Get.put<AiChatController>(h.controller);
    h.users.add('alice');
    await tester.binding.setSurfaceSize(const Size(430, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      GetMaterialApp(getPages: AiChatRoutes.pages, initialRoute: initialRoute),
    );
    await pumpFrames(tester);
    return h;
  }

  /// Saved trips screen with one trip the assistant created and the user saved.
  Future<Harness> pumpSaved(WidgetTester tester) async {
    final h = await pumpApp(
      tester,
      initialRoute: AiChatRoutes.saved,
      replies: [fixture('chat_trip_created.json')],
    );
    h.controller.send('plan');
    await pumpFrames(tester);
    h.controller.saveTrip(h.controller.tripDraft!);
    await pumpFrames(tester);
    return h;
  }

  testWidgets('explains how to save when there are no trips', (tester) async {
    await pumpApp(tester, initialRoute: AiChatRoutes.saved);
    expect(find.textContaining('No saved trips yet'), findsOneWidget);
  });

  testWidgets('a saved trip is listed and reopens with its days', (
    tester,
  ) async {
    await pumpSaved(tester);

    expect(find.text('2-day trip · 2 travelers'), findsOneWidget);
    expect(find.textContaining('The Egyptian Museum'), findsOneWidget);

    await tester.tap(find.text('2-day trip · 2 travelers'));
    await pumpFrames(tester);
    expect(find.byType(TripPlanScreen), findsOneWidget);
    expect(find.text('Day 1'), findsOneWidget);
    expect(find.text('Day 2'), findsOneWidget);
    // Opened from the saved list, not as a draft: nothing to save again.
    expect(find.byKey(const Key('save-trip')), findsNothing);
    expect(find.byKey(const Key('add-trip-to-list')), findsOneWidget);
  });

  testWidgets('swiping a saved trip deletes it', (tester) async {
    final h = await pumpSaved(tester);

    await tester.drag(
      find.text('2-day trip · 2 travelers'),
      const Offset(-600, 0),
    );
    await pumpFrames(tester);
    expect(find.textContaining('No saved trips yet'), findsOneWidget);
    expect(h.local.trips, isEmpty);
  });

  testWidgets('new conversation asks first, then clears the chat', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      initialRoute: AiChatRoutes.chat,
      replies: [fixture('chat_ask_preferences.json')],
    );
    await tester.enterText(find.byKey(const Key('chat-input')), 'Plan a trip');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await pumpFrames(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(h.controller.messages, hasLength(2));

    await tester.tap(find.byTooltip('New conversation'));
    await pumpFrames(tester);
    await tester.tap(find.text('Cancel'));
    await pumpFrames(tester);
    expect(h.controller.messages, hasLength(2));

    await tester.tap(find.byTooltip('New conversation'));
    await pumpFrames(tester);
    await tester.tap(find.text('Start new'));
    await pumpFrames(tester);
    expect(h.controller.messages, isEmpty);
    expect(h.controller.session.value.preferences.isEmpty, isTrue);
    expect(find.text('Plan your days in Cairo and Giza'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/ai_chat/presentation/screens/chat_screen.dart';
import 'package:waylora/features/ai_chat/presentation/screens/trip_plan_screen.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/message_bubble.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/trip_card.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/trip_day_card.dart';

import 'ai_chat_controller_test.dart' show Harness;
import 'fakes.dart';

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  Future<Harness> pumpChat(
    WidgetTester tester, {
    List<Object> replies = const [],
    String? uid = 'alice',
  }) async {
    final h = Harness(replies);
    Get.put<AiChatController>(h.controller);
    await tester.pumpWidget(const GetMaterialApp(home: ChatScreen()));
    h.users.add(uid);
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    return h;
  }

  Future<void> sendText(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('chat-input')), text);
    await tester.pump(); // the send button enables once there is text
    await tester.tap(find.byKey(const Key('chat-send')));
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
  }

  testWidgets('asks signed-out users to sign in', (tester) async {
    await pumpChat(tester, uid: null);
    expect(find.text('Sign in to use the trip assistant'), findsOneWidget);
    expect(find.byKey(const Key('chat-input')), findsNothing);
  });

  testWidgets('shows suggestions in an empty conversation', (tester) async {
    await pumpChat(tester);
    expect(find.text('Plan your days anywhere in Egypt'), findsOneWidget);
    expect(find.text('Plan a 2-day trip in Cairo'), findsOneWidget);
  });

  testWidgets('sends a message and shows the reply and missing details', (
    tester,
  ) async {
    final h = await pumpChat(
      tester,
      replies: [fixture('chat_ask_preferences.json')],
    );
    await sendText(tester, 'Plan 2 days in Cairo');

    expect(h.remote.bodies.single['message'], 'Plan 2 days in Cairo');
    expect(find.text('Plan 2 days in Cairo'), findsOneWidget);
    expect(
      find.text(
        'How many travelers, and is the budget per person or for the group?',
      ),
      findsOneWidget,
    );
    // Known preferences and what is still missing.
    expect(find.text('Cairo'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    // Missing details follow as outlined chips (the row scrolls sideways).
    expect(find.text('Travelers'), findsOneWidget);
    expect(find.text('Foreigner or Egyptian'), findsOneWidget);
  });

  testWidgets('shows a trip card when the assistant creates a trip', (
    tester,
  ) async {
    await pumpChat(tester, replies: [fixture('chat_trip_created.json')]);
    await sendText(tester, 'Plan it');
    expect(find.byType(TripCard), findsOneWidget);
    expect(find.text('2-day trip · Cairo'), findsOneWidget);
    expect(find.textContaining('+ unknown'), findsOneWidget);
  });

  testWidgets('marks the older trip card when a later reply updates the trip', (
    tester,
  ) async {
    await pumpChat(
      tester,
      replies: [
        fixture('chat_trip_created.json'),
        fixture('chat_trip_updated.json'),
      ],
    );
    await sendText(tester, 'Plan it');
    await sendText(tester, 'Swap the museum');
    expect(find.byType(TripCard), findsNWidgets(2));
    expect(find.text('Updated later · View latest'), findsOneWidget);
    expect(find.text('Changed: day 2'), findsOneWidget);
  });

  testWidgets('shows a readable error and retries the failed message', (
    tester,
  ) async {
    final h = await pumpChat(
      tester,
      replies: [
        const AiChatApiException('network'),
        fixture('chat_ask_preferences.json'),
      ],
    );
    await sendText(tester, 'hello');
    expect(find.byKey(const Key('chat-error')), findsOneWidget);
    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Not sent · Tap to retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    expect(find.byKey(const Key('chat-error')), findsNothing);
    expect(h.remote.bodies, hasLength(2));
    expect(h.remote.bodies[0]['requestId'], h.remote.bodies[1]['requestId']);
  });

  testWidgets('lays out Arabic messages right-to-left', (tester) async {
    const arabic = 'عايز خطة يومين في القاهرة';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MessageBubble(
                message: ChatMessage(
                  id: 'a',
                  role: ChatRole.user,
                  text: arabic,
                  createdAt: DateTime(2026),
                ),
              ),
              MessageBubble(
                message: ChatMessage(
                  id: 'b',
                  role: ChatRole.assistant,
                  text: 'Here is your plan',
                  createdAt: DateTime(2026),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    TextDirection directionOf(String text) => tester
        .widget<Directionality>(
          find
              .ancestor(
                of: find.text(text),
                matching: find.byType(Directionality),
              )
              .first,
        )
        .textDirection;
    expect(directionOf(arabic), TextDirection.rtl);
    expect(directionOf('Here is your plan'), TextDirection.ltr);
  });

  group('TripPlanScreen', () {
    late Harness h;
    late TripPlan trip;
    final opened = <String>[];

    Future<void> pumpTrip(
      WidgetTester tester, {
      List<int> changedDays = const [],
    }) async {
      h = Harness();
      Get.put<AiChatController>(h.controller);
      h.users.add('alice');
      trip = TripPlan.fromJson(
        fixture('chat_trip_created.json')['tripDraft'] as Map<String, dynamic>,
      );
      opened.clear();
      await tester.binding.setSurfaceSize(const Size(430, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        GetMaterialApp(
          home: TripPlanScreen(
            args: TripPlanArgs(trip: trip, changedDays: changedDays),
            onOpenPlace: opened.add,
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('shows days, honest costs and the budget verdict', (
      tester,
    ) async {
      await pumpTrip(tester);
      expect(find.text('Day 1'), findsOneWidget);
      expect(find.text('Day 2'), findsOneWidget);
      expect(find.text('The Egyptian Museum'), findsOneWidget);
      expect(find.text('1,100 EGP tickets'), findsOneWidget);
      expect(find.text('Free entry'), findsOneWidget);
      expect(find.text('Price unknown'), findsNWidgets(2));
      expect(find.text('Verified'), findsNWidgets(2));
      expect(find.text('Unconfirmed'), findsNWidgets(2));
      expect(find.textContaining('min walk'), findsOneWidget);
      expect(find.textContaining('straight line'), findsWidgets);
      expect(find.textContaining("Can't confirm it fits"), findsOneWidget);
      expect(
        find.textContaining('Not included (price unknown)'),
        findsOneWidget,
      );
    });

    testWidgets('highlights the days the last edit changed', (tester) async {
      await pumpTrip(tester, changedDays: [2]);
      final cards = tester
          .widgetList<TripDayCard>(find.byType(TripDayCard))
          .toList();
      expect(cards.map((c) => c.highlighted), [false, true]);
    });

    testWidgets('opens a place and adds it to My List', (tester) async {
      await pumpTrip(tester);
      await tester.tap(find.text('The Egyptian Museum'));
      expect(opened, ['egyptian_museum']);

      await tester.tap(find.byTooltip('Add to My List').first);
      await tester.pump();
      expect(h.visitList, contains('egyptian_museum'));
      expect(find.byTooltip('In My List'), findsOneWidget);
    });

    testWidgets('saves the trip', (tester) async {
      await pumpTrip(tester);
      expect(find.text('Save trip'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-trip')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
      expect(h.local.trips.keys, [trip.id]);
    });
  });
}

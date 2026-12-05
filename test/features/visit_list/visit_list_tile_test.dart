import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_sort_bar.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_tile.dart';

const _attraction = AttractionModel(
  id: 'egyptian_museum',
  name: 'The Egyptian Museum',
  category: 'Museums',
  subtitleCategory: 'Museums & History',
  description: '',
  address: 'Tahrir Square',
  imageUrl: '',
  rating: 4.8,
  reviewCount: 10,
  latitude: 30,
  longitude: 31,
  distanceMeters: 100,
  isOpenNow: true,
  isIndoor: true,
);

void main() {
  late int commits;

  Future<void> pumpTile(WidgetTester tester, {bool visited = false}) {
    var item = VisitListItem.fromAttraction(_attraction);
    if (visited) item = item.markVisited(true);
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisitListTile(
            item: item,
            onTap: () {},
            onVisitedChanged: () => commits++,
            onDismissed: () {},
          ),
        ),
      ),
    );
  }

  Finder toggle() => find.byTooltip('Mark as visited');

  setUp(() => commits = 0);

  testWidgets('confirms in place, then commits once after the exit', (
    tester,
  ) async {
    await pumpTile(tester);
    await tester.tap(toggle());
    await tester.pump(const Duration(milliseconds: 300));

    // Confirming: the toggle now offers Undo and nothing is committed yet.
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(commits, 0);

    await tester.pump(const Duration(milliseconds: 500)); // confirm delay
    await tester.pumpAndSettle(); // exit animation
    expect(commits, 1);
  });

  testWidgets('a second tap during the confirmation cancels it', (
    tester,
  ) async {
    await pumpTile(tester);
    await tester.tap(toggle());
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(commits, 0);
    expect(find.byTooltip('Mark as visited'), findsOneWidget);
  });

  testWidgets('visited places confirm the move back to To visit', (
    tester,
  ) async {
    await pumpTile(tester, visited: true);
    await tester.tap(find.byTooltip('Mark as not visited'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('Undo'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(commits, 1);
  });

  testWidgets('row and sort bar mirror in right-to-left', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Column(
              children: [
                VisitListSortBar(
                  count: 3,
                  tab: VisitListTab.toVisit,
                  sort: VisitListSort.recent,
                  onChanged: (_) {},
                ),
                VisitListTile(
                  item: VisitListItem.fromAttraction(_attraction),
                  onTap: () {},
                  onVisitedChanged: () {},
                  onDismissed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    // The visited circle is on the end side: the left in RTL.
    final circle = tester.getCenter(toggle());
    final name = tester.getCenter(find.text(_attraction.name));
    expect(circle.dx, lessThan(name.dx));
    // The sort control sits on the left, the count on the right.
    final sort = tester.getCenter(find.text('Recently added'));
    final count = tester.getCenter(find.text('3 places'));
    expect(sort.dx, lessThan(count.dx));
  });
}

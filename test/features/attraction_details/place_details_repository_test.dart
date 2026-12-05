import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attraction_details/data/datasources/mock_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';
import 'package:waylora/features/attraction_details/data/repositories/place_details_repository.dart';

class _FakeRemote implements PlaceDetailsDataSource {
  int calls = 0;
  bool fail = false;

  @override
  Future<PlaceDetails?> fetch(String placeId) async {
    calls++;
    if (fail) throw Exception('network down');
    return PlaceDetails(rawOpeningHours: 'Mo-Fr 10:00-18:00');
  }
}

void main() {
  late _FakeRemote remote;

  PlaceDetailsRepository build({bool hasRemote = true}) =>
      PlaceDetailsRepository(
        remote: remote,
        mock: const MockPlaceDetailsDataSource(),
        hasRemote: hasRemote,
      );

  setUp(() => remote = _FakeRemote());

  test('serves sample places from the mock without calling the API', () async {
    final details = await build().getDetails('egyptian_museum');
    expect(details?.openingHours, isNotNull);
    expect(remote.calls, 0);
  });

  test('caches each place for the session', () async {
    final repository = build();
    await repository.getDetails('geo_1');
    await repository.getDetails('geo_1');
    expect(remote.calls, 1);
  });

  test('does not cache failures, so a retry hits the network again', () async {
    final repository = build();
    remote.fail = true;
    await expectLater(repository.getDetails('geo_1'), throwsException);

    remote.fail = false;
    final details = await repository.getDetails('geo_1');
    expect(details?.rawOpeningHours, 'Mo-Fr 10:00-18:00');
    expect(remote.calls, 2);
  });

  test('returns null without an API key for non-sample places', () async {
    expect(await build(hasRemote: false).getDetails('geo_1'), isNull);
    expect(remote.calls, 0);
  });
}

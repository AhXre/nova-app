import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/config/nova_api_config.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/models/reminder.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/outbox/nova_outbox.dart';
import 'package:nova_app/data/repository/nova_repository.dart';

const String testBaseUrl = 'http://nova.test/api/v1';

Future<NovaRepository> buildRepository({
  required MockClient client,
  FakeConnectivity? connectivity,
  NovaTokenStore? tokens,
  NovaOutbox? outbox,
  NovaEventClient? events,
  NovaOrigin origin = NovaOrigin.mobile,
  bool signIn = true,
}) async {
  final tokenStore = tokens ?? InMemoryTokenStore();
  if (signIn) {
    await tokenStore.saveUserTokens(
      access: 'user-token',
      refresh: 'user-refresh',
    );
  }
  final repository = NovaRepository(
    api: NovaApiClient(
      httpClient: client,
      baseUrl: testBaseUrl,
      tokenStore: tokenStore,
    ),
    events:
        events ??
        NovaEventClient(
          url: 'ws://nova.test/ws/v1/events',
          allowConnection: false,
        ),
    connectivity: connectivity ?? FakeConnectivity(),
    tokens: tokenStore,
    outbox: outbox ?? NovaOutbox(storage: InMemoryOutboxStorage()),
    origin: origin,
  );
  return repository;
}

/// Seeds the repository with real synced snapshots so widget tests exercise
/// the production cache instead of the old read-only gallery fixtures.
Future<void> seedDemoReminders(NovaRepository repository) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(int dayOffset, int hour, int minute) =>
      today.add(Duration(days: dayOffset, hours: hour, minutes: minute)).toUtc();
  void add(
    String id,
    String content,
    DateTime dueAt,
    NovaReminderStatus status,
    NovaReminderOrigin origin,
    int version,
  ) {
    repository.applyReminder(
      NovaReminder(
        id: id,
        content: content,
        dueAt: dueAt,
        version: version,
        status: status,
        origin: origin,
      ),
    );
  }

  add(
    'rem-dentist',
    'Llamar al dentista',
    at(1, 17, 0),
    NovaReminderStatus.pending,
    NovaReminderOrigin.device,
    1,
  );
  add(
    'rem-backup',
    'Revisar backup de SQLite',
    at(0, 19, 30),
    NovaReminderStatus.snoozed,
    NovaReminderOrigin.desktop,
    3,
  );
  add(
    'rem-sensors',
    'Comprar sensores DHT22',
    at(5, 11, 0),
    NovaReminderStatus.pending,
    NovaReminderOrigin.mobile,
    2,
  );
}

http.Response jsonResponse(Object body, [int status = 200]) {
  return http.Response(
    body is String ? body : jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json'},
  );
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  // A jump to the end of a scroll view leaves a driven scroll activity that
  // ignores pointers until it settles; wait before dispatching the tap.
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> enterVisibleText(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
}

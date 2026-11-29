import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_event_client.dart';

import 'test_helpers.dart';

NovaEvent _fired({required String reminderId, String? fireId}) {
  final payload = <String, dynamic>{
    'event_type': 'reminder.fired',
    'reminder_id': reminderId,
    'user_id': 'user-1',
  };
  if (fireId != null) payload['fire_id'] = fireId;
  return NovaEvent('reminder.fired', payload);
}

void main() {
  test(
    'mismo fire_id solo notifica una vez y conserva el reminder anterior',
    () async {
      final repository = await buildRepository(
        client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
      );
      addTearDown(repository.dispose);
      var notifications = 0;
      repository.addListener(() => notifications++);

      repository.handleRemoteEvent(
        _fired(reminderId: 'rem-1', fireId: 'fire-1'),
      );
      expect(repository.lastReminderId, 'rem-1');
      expect(notifications, 1);

      repository.handleRemoteEvent(
        _fired(reminderId: 'rem-2', fireId: 'fire-1'),
      );
      expect(repository.lastReminderId, 'rem-1');
      expect(notifications, 1);
    },
  );

  test('distintos fire_id notifican cada disparo', () async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    var notifications = 0;
    repository.addListener(() => notifications++);

    repository.handleRemoteEvent(_fired(reminderId: 'rem-1', fireId: 'fire-1'));
    repository.handleRemoteEvent(_fired(reminderId: 'rem-2', fireId: 'fire-2'));

    expect(notifications, 2);
    expect(repository.lastReminderId, 'rem-2');
  });

  test('eventos antiguos sin fire_id siguen notificando', () async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    var notifications = 0;
    repository.addListener(() => notifications++);

    repository.handleRemoteEvent(_fired(reminderId: 'legacy-1'));
    repository.handleRemoteEvent(_fired(reminderId: 'legacy-2'));

    expect(notifications, 2);
    expect(repository.lastReminderId, 'legacy-2');
  });

  test(
    'tras revocar el dispositivo el mismo fire_id vuelve a notificar',
    () async {
      final repository = await buildRepository(
        client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
      );
      addTearDown(repository.dispose);
      var notifications = 0;
      repository.addListener(() => notifications++);

      repository.handleRemoteEvent(
        _fired(reminderId: 'rem-1', fireId: 'fire-1'),
      );
      expect(notifications, 1);

      await repository.handleDeviceRevoked();
      notifications = 0;

      repository.handleRemoteEvent(
        _fired(reminderId: 'rem-2', fireId: 'fire-1'),
      );
      expect(notifications, 1);
      expect(repository.lastReminderId, 'rem-2');
    },
  );

  test('tras signOut el mismo fire_id vuelve a notificar', () async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    var notifications = 0;
    repository.addListener(() => notifications++);

    repository.handleRemoteEvent(_fired(reminderId: 'rem-1', fireId: 'fire-1'));
    expect(notifications, 1);

    await repository.signOut();
    notifications = 0;

    repository.handleRemoteEvent(_fired(reminderId: 'rem-2', fireId: 'fire-1'));
    expect(notifications, 1);
    expect(repository.lastReminderId, 'rem-2');
  });

  test('tras expirar la sesión el mismo fire_id vuelve a notificar', () async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    var notifications = 0;
    repository.addListener(() => notifications++);

    repository.handleRemoteEvent(_fired(reminderId: 'rem-1', fireId: 'fire-1'));
    expect(notifications, 1);

    repository.handleUserSessionExpired();
    notifications = 0;

    repository.handleRemoteEvent(_fired(reminderId: 'rem-2', fireId: 'fire-1'));
    expect(notifications, 1);
    expect(repository.lastReminderId, 'rem-2');
  });
}

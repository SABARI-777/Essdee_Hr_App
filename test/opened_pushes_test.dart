import 'package:essdee_hr/services/push/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a launch push found before the shell listens reaches it', () async {
    final pushes = OpenedPushes()..addLaunch({'name': 'L1'});
    expect(await pushes.stream.first, {'name': 'L1'});
  });

  test('a launch push found after the shell listens still reaches it', () async {
    final pushes = OpenedPushes();
    final received = <Map<String, dynamic>>[];
    final subscription = pushes.stream.listen(received.add);
    await Future<void>.delayed(Duration.zero);

    pushes.addLaunch({'name': 'L1'});
    await Future<void>.delayed(Duration.zero);

    expect(received, [{'name': 'L1'}]);
    await subscription.cancel();
  });

  test('the launch push opens only once', () async {
    final pushes = OpenedPushes()..addLaunch({'name': 'L1'});
    await pushes.stream.first;
    final again = <Map<String, dynamic>>[];
    final subscription = pushes.stream.listen(again.add);
    await Future<void>.delayed(Duration.zero);
    expect(again, isEmpty);
    await subscription.cancel();
  });

  test('a launch push from before logout does not open for the next user', () async {
    final pushes = OpenedPushes()..addLaunch({'name': 'L1'});
    pushes.clearLaunch();
    final seen = <Map<String, dynamic>>[];
    final subscription = pushes.stream.listen(seen.add);
    await Future<void>.delayed(Duration.zero);
    expect(seen, isEmpty);
    await subscription.cancel();
  });
}

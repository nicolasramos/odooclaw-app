import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/core/gateway_client.dart';
import 'package:odooclaw_app/core/sse.dart';
import 'package:odooclaw_app/features/chat/chat_controller.dart';

/// A fake gateway that fails the first N sends, then succeeds.
class _FlakyGateway extends GatewayClient {
  _FlakyGateway({required this.failuresBeforeSuccess})
      : super(baseUrl: 'http://fake', token: 't');

  int failuresBeforeSuccess;
  int sendCount = 0;

  @override
  Future<void> sendMessage({
    required String sessionId,
    String? text,
    List<int>? audio,
    String? clientMessageId,
    void Function(SseEvent event)? onEvent,
    void Function(AppError error)? onError,
  }) async {
    sendCount++;
    if (sendCount <= failuresBeforeSuccess) {
      onError?.call(const GatewayError('simulated network failure'));
      return;
    }
    onEvent?.call(SseEvent('delta', {'text': 'hola'}));
    onEvent?.call(SseEvent('done', const {}));
  }
}

/// A gateway that always fails.
class _AlwaysFailingGateway extends GatewayClient {
  _AlwaysFailingGateway() : super(baseUrl: 'http://fake', token: 't');

  @override
  Future<void> sendMessage({
    required String sessionId,
    String? text,
    List<int>? audio,
    String? clientMessageId,
    void Function(SseEvent event)? onEvent,
    void Function(AppError error)? onError,
  }) async {
    onError?.call(const GatewayError('simulated network failure'));
  }
}

void main() {
  group('ChatController — failed message marking (CA14, NRA-6112 review)', () {
    test('error marks the USER message as failed, not the reply bubble',
        () async {
      final gateway = _AlwaysFailingGateway();
      final controller = ChatController(gateway, 's1');
      // Seed a loaded state.
      controller.state = ChatLoaded(sessionId: 's1', messages: []);

      await controller.sendText('hello');

      final state = controller.state as ChatLoaded;
      final failed = state.messages.where((m) => m.failed).toList();
      expect(failed.length, 1);
      expect(failed.single.isUser, isTrue,
          reason: 'the failed bubble must be the user message');
      expect(failed.single.text, 'hello');
      // The empty reply bubble must be gone, never left as "not sent".
      expect(state.messages.where((m) => !m.isUser && m.isStreaming),
          isEmpty);
    });

    test('retry re-sends the user message once', () async {
      // Fail the first send AND the automatic retry; the manual retry
      // is the third send, which succeeds.
      final gateway = _FlakyGateway(failuresBeforeSuccess: 2);
      final controller = ChatController(gateway, 's1');
      controller.state = ChatLoaded(sessionId: 's1', messages: []);

      await controller.sendText('hello');
      var state = controller.state as ChatLoaded;
      expect(state.messages.where((m) => m.failed), isNotEmpty);

      final failedId = state.messages.firstWhere((m) => m.failed).id;
      await controller.retryFailed(failedId);

      state = controller.state as ChatLoaded;
      expect(state.messages.where((m) => m.failed), isEmpty,
          reason: 'after a successful retry no message stays failed');
      // 2 failed sends (original + auto retry), then the manual retry.
      expect(gateway.sendCount, 3);
    });

    test('a persistent failure retries once and then stops', () async {
      final gateway = _FlakyGateway(failuresBeforeSuccess: 99);
      final controller = ChatController(gateway, 's1');
      controller.state = ChatLoaded(sessionId: 's1', messages: []);

      await controller.sendText('hello');
      expect(gateway.sendCount, 2,
          reason: 'one automatic retry (CA14), then stop');
    });
  });
}

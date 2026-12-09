import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/deep_link.dart';
import '../core/gateway_client.dart';

/// Push service (D9, CA13).
///
/// The app registers the device token and resolves the deep link: a push
/// carrying `{session_id}` opens THAT thread, not the list. The emitter
/// (proactive engine) is a separate issue — here we only receive, route
/// and open.
class PushService {
  PushService(this._messaging);

  /// Lazy constructor: holds no Firebase reference until [init] proves
  /// Firebase is initialized (NRA-6112 round 5). [init] is a no-op when
  /// `Firebase.apps` is empty.
  PushService._lazy();

  /// Test-visible lazy constructor (NRA-6112 round 6).
  PushService.forTest();

  FirebaseMessaging? _messaging;

  bool _initialized = false;

  /// Registers the device and wires the message handlers (CA13, D9).
  ///
  /// [onDeepLink] is called for every push that carries a session: the
  /// app navigates to THAT thread, whether the app was in the foreground,
  /// opened from the background, or cold-started by the push.
  Future<void> init({
    required void Function(DeepLink link) onDeepLink,
    GatewayClient? gateway,
  }) async {
    // GUARD (NRA-6112 round 5): no Firebase app -> no push, never a
    // crash. The app boots and works without FCM.
    if (Firebase.apps.isEmpty) return;
    _messaging ??= FirebaseMessaging.instance;
    if (_initialized) return;
    _initialized = true;

    await _messaging!.requestPermission();
    final token = await _messaging!.getToken();
    if (token != null && gateway != null) {
      // POST /app/devices is a declared contract (D9).
      try {
        await gateway.registerDevice(token: token);
      } catch (_) {
        // Registration failure must never crash the app; the next
        // launch retries.
      }
    }

    FirebaseMessaging.onMessage.listen((message) {
      final link = _resolveDeepLink(message);
      if (link != null) onDeepLink(link);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final link = _resolveDeepLink(message);
      if (link != null) onDeepLink(link);
    });

    // Cold start: the app was closed and the push opened a session (CA13).
    final initial = await _messaging!.getInitialMessage();
    if (initial != null) {
      final link = _resolveDeepLink(initial);
      if (link != null) onDeepLink(link);
    }
  }

  DeepLink? _resolveDeepLink(RemoteMessage message) {
    final sessionId = message.data['session_id'];
    if (sessionId is String && sessionId.isNotEmpty) {
      return SessionDeepLink(sessionId);
    }
    return const SessionListDeepLink();
  }
}

/// The push service, LAZY and GUARDED (NRA-6112 round 5).
///
/// `FirebaseMessaging.instance` throws `[core/no-app]` when no Firebase
/// app is initialized, and this repo never calls `Firebase.initializeApp()`
/// (the client's Firebase project arrives with the deployment). Reading
/// the instance eagerly — before `runApp` — crashed every device.
///
/// The service therefore holds NO Firebase reference until [init] proves
/// Firebase is usable: [initPush] checks `Firebase.apps` first and wires
/// the handlers only then. Without Firebase the app simply receives no
/// push — never a crash.
final pushServiceProvider = Provider<PushService>((ref) {
  return PushService._lazy();
});

extension PushServiceLazy on PushService {
  /// Whether FCM can be used right now (an app is initialized).
  bool get firebaseAvailable => Firebase.apps.isNotEmpty;
}

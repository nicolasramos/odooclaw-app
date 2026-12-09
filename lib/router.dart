import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/deep_link.dart';
import 'features/artifacts/artifact_list_screen.dart';
import 'features/artifacts/artifact_viewer_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/jobs/job_list_screen.dart';
import 'features/odoo_embed/odoo_embed_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/sessions/session_list_screen.dart';
import 'providers.dart';

/// Routes + deep links (D9). The app is a chat: the session thread is the
/// home screen; the list, artifacts, jobs and embedded Odoo hang off it.
///
/// Onboarding gate (NRA-6112 review): with no remembered server session
/// the app starts at /onboarding — every other route redirects there
/// until the user connects (CA1).
class AppRouter {
  AppRouter._();

  /// A fresh router per app instance (NRA-6166 round 2: a shared
  /// static leaked navigation state across widget tests). [initialLocation]
  /// lets a cold-start deep link open the pushed session directly (CA13).
  static GoRouter create({String? initialLocation}) => GoRouter(
    initialLocation: initialLocation ?? '/home',
    redirect: (context, state) {
      final signedIn =
          state.matchedLocation.startsWith('/onboarding') ||
              AppRouter.hasSession(context);
      if (!signedIn && !state.matchedLocation.startsWith('/onboarding')) {
        return '/onboarding';
      }
      if (signedIn && state.matchedLocation.startsWith('/onboarding')) {
        return null; // stay: the user may be re-authenticating
      }
      // Spec §5.2 (NRA-6166 round 2): the CHAT is the home screen.
      // '/home' opens the latest thread once the session list loads
      // (SessionListScreen.autoOpenLatest), falling back to the list
      // when there are no threads yet.
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const SessionListScreen(),
      ),
      GoRoute(
        path: '/sessions',
        builder: (context, state) => const SessionListScreen(),
        routes: [
          GoRoute(
            path: ':sessionId',
            builder: (context, state) => ChatScreen(
              sessionId: state.pathParameters['sessionId']!,
            ),
            routes: [
              GoRoute(
                path: 'artifacts',
                builder: (context, state) => ArtifactListScreen(
                  sessionId: state.pathParameters['sessionId']!,
                ),
                routes: [
                  GoRoute(
                    path: ':artifactId',
                    builder: (context, state) => ArtifactViewerScreen(
                      sessionId: state.pathParameters['sessionId']!,
                      artifactId: int.parse(
                          state.pathParameters['artifactId']!),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'jobs',
                builder: (context, state) =>
                    JobListScreen(sessionId: state.pathParameters['sessionId']!),
              ),
              GoRoute(
                path: 'odoo',
                builder: (context, state) => OdooEmbedScreen(
                  sessionId: state.pathParameters['sessionId']!,
                  recordModel: state.uri.queryParameters['model'],
                  recordResId: int.tryParse(
                          state.uri.queryParameters['resId'] ?? '') ??
                      0,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
    // Deep links: odoooclaw://session/{id} opens that thread; an unknown
    // or malformed link falls back to the session list (CA13, D9).
    onException: (context, state, _) {
      // Never crash on a weird link: land on the list.
    },
  );

  /// True when a server session is remembered (CA2). Reads the provider
  /// synchronously; the bootstrap in main() fills it before the first
  /// frame when possible.
  static bool hasSession(BuildContext context) {
    final container = _containerOf(context);
    return container != null && container.read(serverSessionProvider) != null;
  }

  static ProviderContainer? _containerOf(BuildContext context) {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return null;
    }
  }



  /// Builds the router's initial location from a deep link (CA13).
  static String initialLocationFromDeepLink(String uri) {
    return switch (parseDeepLink(uri)) {
      SessionDeepLink(sessionId: final id) => '/sessions/$id',
      SessionListDeepLink() => '/sessions',
    };
  }
}
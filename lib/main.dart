import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load the remembered server session BEFORE the first frame so the
  // onboarding gate sees the real state (CA2; NRA-6112 review).
  final container = ProviderContainer();
  await container.read(serverSessionProvider.notifier).load();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const OdooClawApp(),
    ),
  );
}
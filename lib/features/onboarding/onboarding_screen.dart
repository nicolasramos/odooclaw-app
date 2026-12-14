import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../core/errors.dart';
import '../../providers.dart';

/// Alta y sesión (spec §5.1): URL de Odoo, usuario, contraseña.
///
/// CA1: un usuario nuevo entra solo con la URL y sus credenciales — no
/// hay fichero de configuración ni build por cliente. CA2: la contraseña
/// nunca se persiste; el servidor y la token sí.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  final _userController = TextEditingController();
  final _passwordController = TextEditingController();
  final _dbController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _urlController.dispose();
    _userController.dispose();
    _passwordController.dispose();
    _dbController.dispose();
    super.dispose();
  }

  String _errorText(AppLocalizations l10n, AppError error) =>
      switch (error) {
        CredentialsError() => l10n.badCredentials,
        DatabaseMissingError() => l10n.dbMissing,
        UnauthorizedError() => l10n.sessionExpired,
        NotFoundError() => l10n.notFound,
        GatewayError() => l10n.gatewayDown,
        NetworkError() => l10n.noConnection,
        InsecureUrlError() => l10n.urlHttpsRequired,
        _ => l10n.incompleteResponse,
      };

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final url = _urlController.text.trim();
    ref.read(onboardingUrlProvider.notifier).state = url;
    final controller = ref.read(onboardingControllerProvider.notifier);
    final bootstrap = await controller.login(
      odooUrl: url,
      login: _userController.text.trim(),
      password: _passwordController.text,
      db: _dbController.text.trim().isEmpty ? null : _dbController.text.trim(),
    );
    if (bootstrap != null && mounted) {
      // Login succeeded: load the remembered session and go to the list.
      await ref.read(serverSessionProvider.notifier).load();
      if (mounted) context.go('/sessions');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingControllerProvider);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.connectWithOdoo)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Text(
              'OdooClaw',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context)!.onboardingIntro,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            TextFormField(
              controller: _urlController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.odooUrlLabel,
                hintText: AppLocalizations.of(context)!.urlHint,
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppLocalizations.of(context)!.urlRequired
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _userController,
              decoration: InputDecoration(labelText: AppLocalizations.of(context)!.userLabel),
              autocorrect: false,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppLocalizations.of(context)!.userRequired
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.passwordLabel,
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_off
                      : Icons.visibility),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              obscureText: _obscurePassword,
              validator: (v) => (v == null || v.isEmpty)
                  ? AppLocalizations.of(context)!.passwordRequired
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dbController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.dbLabel,
                helperText: AppLocalizations.of(context)!.dbHelper,
              ),
              autocorrect: false,
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: state.isLoading ? null : _submit,
              child: state.isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(AppLocalizations.of(context)!.connect),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorText(l10n, state.error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 64),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'onboarding_controller.dart';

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = ref.read(onboardingControllerProvider.notifier);
    await controller.login(
      odooUrl: _urlController.text.trim(),
      login: _userController.text.trim(),
      password: _passwordController.text,
      db: _dbController.text.trim().isEmpty ? null : _dbController.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingControllerProvider);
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
              'Introduce la URL de tu Odoo y tus credenciales. '
              'La app habla con tu gateway sin configuración adicional.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            TextFormField(
              controller: _urlController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.odooUrlLabel,
                hintText: 'https://mi-odoo.example.com',
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Introduce la URL' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _userController,
              decoration: InputDecoration(labelText: AppLocalizations.of(context)!.userLabel),
              autocorrect: false,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Introduce el usuario' : null,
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
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Introduce la contraseña' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dbController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.dbLabel,
                helperText: 'Déjalo vacío si tu Odoo resuelve la base por host',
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
                  : const Text('Conectar'),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 16),
              Text(
                state.error!,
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
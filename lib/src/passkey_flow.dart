import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/passkey_channel.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';

class PasskeyApp extends StatelessWidget {
  const PasskeyApp({
    super.key,
    required this.vaultPath,
    required this.settings,
    required this.biometrics,
  });

  final String vaultPath;
  final SettingsStore settings;
  final BiometricStore biometrics;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: keyvaultTheme(
        settings.theme == AppThemeChoice.light
            ? Brightness.light
            : Brightness.dark,
      ),
      locale: settings.languageCode == null
          ? null
          : Locale(settings.languageCode!),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PasskeyFlowPage(
        vaultPath: vaultPath,
        biometrics: biometrics,
      ),
    );
  }
}

class PasskeyFlowPage extends StatefulWidget {
  const PasskeyFlowPage({
    super.key,
    required this.vaultPath,
    required this.biometrics,
  });

  final String vaultPath;
  final BiometricStore biometrics;

  @override
  State<PasskeyFlowPage> createState() => _PasskeyFlowPageState();
}

class _PasskeyFlowPageState extends State<PasskeyFlowPage> {
  final _core = RustVaultCore();
  final _password = TextEditingController();
  Map<dynamic, dynamic>? _pending;
  BigInt? _session;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    final session = _session;
    if (session != null) {
      _core.lock(session);
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final pending = await passkeyChannel.invokeMethod<Map<dynamic, dynamic>>(
        'pending',
      );
      if (mounted) {
        setState(() => _pending = pending);
      }
    } catch (_) {
      await _cancel();
    }
  }

  Future<void> _unlock(String password) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await _core.unlockVault(widget.vaultPath, password);
      _session = info.sessionId;
      final rows = _core.listAllPasskeys(info.sessionId);
      await publishPasskeyProviderState(
        unlocked: true,
        passkeys: [
          for (final row in rows)
            {
              'credentialId': row.credentialId,
              'rpId': row.rpId,
              'userName': row.userName,
              'userDisplayName': row.userDisplayName,
            },
        ],
      );
      if (mounted) {
        setState(() => _busy = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorToken(error);
        });
      }
    }
  }

  Future<void> _confirm() async {
    final session = _session;
    final pending = _pending;
    if (session == null || pending == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final requestJson = pending['requestJson'] as String? ?? '';
      final origin = pending['origin'] as String? ?? '';
      final cert = pending['callingCertSha256'] as String? ?? '';
      final hash = pending['clientDataHash'];
      final clientDataHash = hash is Uint8List
          ? hash
          : hash is List
          ? Uint8List.fromList(hash.cast<int>())
          : null;
      final mode = pending['mode'] as String? ?? '';
      if (mode == 'create') {
        final json = _core.createPasskey(
          session,
          requestJson,
          origin,
          callingPackageSigHash: cert.isEmpty ? null : cert,
          clientDataHash: clientDataHash,
        );
        await passkeyChannel.invokeMethod<void>('finishCreate', {
          'responseJson': json,
        });
      } else {
        var credentialId = pending['credentialId'] as String? ?? '';
        if (credentialId.isEmpty) {
          final rpId = _rpId(requestJson);
          final matches = rpId.isEmpty
              ? _core.listAllPasskeys(session)
              : _core.listPasskeysForRp(session, rpId);
          if (matches.isEmpty) {
            throw Exception('not_found');
          }
          credentialId = matches.first.credentialId;
        }
        final json = _core.getPasskeyAssertion(
          session,
          requestJson,
          credentialId,
          origin,
          callingPackageSigHash: cert.isEmpty ? null : cert,
          clientDataHash: clientDataHash,
        );
        await passkeyChannel.invokeMethod<void>('finishGet', {
          'responseJson': json,
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorToken(error);
        });
      }
    }
  }

  Future<void> _cancel() async {
    try {
      await passkeyChannel.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  String _rpId(String requestJson) {
    try {
      final decoded = jsonDecode(requestJson);
      if (decoded is Map && decoded['publicKey'] is Map) {
        return (decoded['publicKey']['rpId'] ??
                decoded['publicKey']['rp']?['id'] ??
                '')
            .toString();
      }
      if (decoded is Map) {
        return (decoded['rpId'] ?? decoded['rp']?['id'] ?? '').toString();
      }
    } catch (_) {}
    return '';
  }

  String _userName(String requestJson) {
    try {
      final decoded = jsonDecode(requestJson);
      final root = decoded is Map && decoded['publicKey'] is Map
          ? decoded['publicKey'] as Map
          : decoded;
      if (root is Map && root['user'] is Map) {
        return (root['user']['name'] ?? '').toString();
      }
    } catch (_) {}
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pending = _pending;
    final requestJson = pending?['requestJson'] as String? ?? '';
    final rp = _rpId(requestJson);
    final user = _userName(requestJson);
    final creating = pending?['mode'] == 'create';
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          _session == null
              ? l10n.passkeyProviderUnlockTitle
              : creating
              ? l10n.passkeyProviderCreateTitle
              : l10n.passkeyProviderGetTitle,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: _session == null
            ? Column(
                children: [
                  Text(l10n.passkeyProviderUnlockBody),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.masterPassword),
                    onSubmitted: _unlock,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.wrongPassword,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : () => _unlock(_password.text),
                    child: Text(l10n.unlockButton),
                  ),
                ],
              )
            : GlassPanel(
                radius: 22,
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      creating
                          ? l10n.passkeyProviderCreateBody(rp, user)
                          : l10n.passkeyProviderGetBody(rp, user),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.genericError,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _confirm,
                      child: Text(l10n.passkeyProviderConfirm),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: Text(l10n.passkeyProviderCancel),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

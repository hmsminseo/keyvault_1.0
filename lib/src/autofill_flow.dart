import 'dart:async';

import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/rust/api/vault.dart' as rust;
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:material_ui/material_ui.dart';

const autofillChannel = MethodChannel('app.keyvault/autofill');

const autofillHiddenFields = {
  'android_package',
  'android_cert',
  'history',
  'password_history',
};

class AutofillLoginChoice {
  const AutofillLoginChoice({
    required this.id,
    required this.title,
    required this.username,
  });

  final String id;
  final String title;
  final String username;
}

/// Unlock screen. Fingerprint is offered. The master password is the other path.
class AutofillUnlockPage extends StatelessWidget {
  const AutofillUnlockPage({
    super.key,
    required this.onFingerprint,
    required this.onPassword,
    this.error,
  });

  final VoidCallback? onFingerprint;
  final ValueChanged<String> onPassword;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.autofillUnlockTitle)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            GlassPanel(
              radius: 28,
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Icon(Icons.fingerprint, size: 72),
                  const SizedBox(height: 16),
                  Text(
                    l10n.autofillUseFingerprint,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.autofillUnlockBody, textAlign: TextAlign.center),
                  if (onFingerprint != null) ...[
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: onFingerprint,
                      child: Text(l10n.autofillUseFingerprint),
                    ),
                  ],
                ],
              ),
            ),
            const Spacer(),
            _PasswordEntry(
              label: l10n.masterPassword,
              action: l10n.autofillUsePassword,
              error: error,
              onSubmit: onPassword,
            ),
          ],
        ),
      ),
    );
  }
}

class AutofillPickPage extends StatelessWidget {
  const AutofillPickPage({
    super.key,
    required this.choices,
    required this.onPick,
  });

  final List<AutofillLoginChoice> choices;
  final ValueChanged<AutofillLoginChoice> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.autofillPickTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          for (final choice in choices) ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.all(4),
              child: ListTile(
                title: Text(choice.title),
                subtitle: Text(choice.username),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onPick(choice),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class AutofillSavePage extends StatelessWidget {
  const AutofillSavePage({
    super.key,
    required this.update,
    required this.title,
    required this.username,
    required this.onConfirm,
    required this.onCancel,
  });

  final bool update;
  final String title;
  final String username;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  update ? l10n.autofillUpdateTitle : l10n.autofillSaveTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(update ? l10n.autofillUpdateBody : l10n.autofillSaveBody),
                const SizedBox(height: 12),
                Text(l10n.autofillSaveFor(title)),
                Text(username, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
                    FilledButton(
                      onPressed: onConfirm,
                      child: Text(
                        update ? l10n.autofillUpdateAction : l10n.save,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Don't fill is the filled button. Trusting a new signature asks for the
/// master password and never for a fingerprint.
class AutofillSignerPage extends StatelessWidget {
  const AutofillSignerPage({
    super.key,
    required this.onDontFill,
    required this.onTrust,
    this.askingPassword = false,
    this.error,
  });

  final VoidCallback onDontFill;
  final ValueChanged<String> onTrust;
  final bool askingPassword;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.autofillSignerTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.autofillSignerBody),
                const SizedBox(height: 8),
                Text(l10n.autofillTrustBody),
                if (askingPassword) ...[
                  const SizedBox(height: 12),
                  _PasswordEntry(
                    label: l10n.masterPassword,
                    action: l10n.autofillTrustAction,
                    error: error,
                    onSubmit: onTrust,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => onTrust(''),
                    child: Text(l10n.autofillTrustSignature),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: onDontFill,
                  child: Text(l10n.autofillDontFill),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordEntry extends StatefulWidget {
  const _PasswordEntry({
    required this.label,
    required this.action,
    required this.onSubmit,
    this.error,
  });

  final String label;
  final String action;
  final String? error;
  final ValueChanged<String> onSubmit;

  @override
  State<_PasswordEntry> createState() => _PasswordEntryState();
}

class _PasswordEntryState extends State<_PasswordEntry> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.clear();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          obscureText: true,
          autofillHints: const [],
          enableIMEPersonalizedLearning: false,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: widget.error,
          ),
          onSubmitted: widget.onSubmit,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => widget.onSubmit(_controller.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

String _maskedCardNumber(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 4) {
    return '••••';
  }
  return '•••• ${digits.substring(digits.length - 4)}';
}

class AutofillApp extends StatelessWidget {
  const AutofillApp({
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
    final glass = settings.liquidGlass;
    final mode = switch (settings.theme) {
      AppThemeChoice.light => ThemeMode.light,
      AppThemeChoice.system => ThemeMode.system,
      AppThemeChoice.dark => ThemeMode.dark,
    };
    final language = settings.languageCode;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: glass
          ? liquidGlassTheme(
              reduced: settings.reduceTransparency,
              brightness: Brightness.light,
            )
          : keyvaultTheme(Brightness.light),
      darkTheme: glass
          ? liquidGlassTheme(
              reduced: settings.reduceTransparency,
              brightness: Brightness.dark,
            )
          : keyvaultTheme(Brightness.dark),
      themeMode: mode,
      themeAnimationDuration: Duration.zero,
      locale: language == null ? null : Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: GlassBackdrop(
        child: AutofillGate(
          vaultPath: vaultPath,
          biometrics: biometrics,
          biometricEnabled: settings.biometricEnabled,
        ),
      ),
    );
  }
}

class AutofillGate extends StatefulWidget {
  const AutofillGate({
    super.key,
    required this.vaultPath,
    required this.biometrics,
    required this.biometricEnabled,
  });

  final String vaultPath;
  final BiometricStore biometrics;
  final bool biometricEnabled;

  @override
  State<AutofillGate> createState() => _AutofillGateState();
}

class _Pending {
  _Pending(this.raw);

  final Map<String, String> raw;

  String get mode => raw['mode'] ?? '';
  String get package => raw['package'] ?? '';
  String get cert => raw['cert'] ?? '';
  String get host => raw['host'] ?? '';
  String get title => raw['title'] ?? '';
  String get username => raw['username'] ?? '';
  String get password => raw['password'] ?? '';
  String get kind => raw['kind'] ?? 'login';
  String get holder => raw['holder'] ?? '';
  String get number => raw['number'] ?? '';
  String get expiry => raw['expiry'] ?? '';
  String get cvv => raw['cvv'] ?? '';
  String get name => raw['name'] ?? '';
  String get email => raw['email'] ?? '';
  String get phone => raw['phone'] ?? '';
  String get address => raw['address'] ?? '';
}

class _AutofillGateState extends State<AutofillGate> {
  _Pending? _pending;
  BigInt? _session;
  String _step = 'loading';
  List<AutofillLoginChoice> _choices = const [];
  bool _update = false;
  bool _askingTrust = false;
  String? _error;
  bool _prompting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_start());
    });
  }

  Future<void> _start() async {
    final raw = await autofillChannel.invokeMapMethod<String, String>(
      'pending',
    );
    if (!mounted) {
      return;
    }
    if (raw == null) {
      await _cancel();
      return;
    }
    _pending = _Pending(raw);
    final active = rust.activeSessionId();
    if (active != BigInt.zero) {
      _session = active;
      await _afterUnlock();
      return;
    }
    setState(() => _step = 'unlock');
    if (widget.biometricEnabled) {
      await _fingerprint();
    }
  }

  Future<void> _fingerprint() async {
    if (_prompting || _step != 'unlock') {
      return;
    }
    _prompting = true;
    final l10n = AppLocalizations.of(context);
    final attempt = await widget.biometrics.reveal(
      title: l10n.autofillUnlockTitle,
      reason: l10n.autofillUnlockBody,
      cancel: l10n.cancel,
    );
    final key = attempt.key;
    _prompting = false;
    if (attempt.outcome != BiometricOutcome.success || key == null) {
      return;
    }
    try {
      final info = await rust.unlockWithKey(
        path: widget.vaultPath,
        vaultKey: key,
      );
      _session = info.sessionId;
      await _afterUnlock();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'wrong_password');
      }
    }
  }

  Future<void> _password(String password) async {
    final clock = await AttemptSample.now();
    try {
      final info = await rust.unlockVault(
        path: widget.vaultPath,
        password: password,
        wallMs: clock.wallMs,
        elapsedMs: clock.elapsedMs,
        bootCount: clock.bootCount,
      );
      _session = info.sessionId;
      _error = null;
      await _afterUnlock();
    } catch (error) {
      if (mounted) {
        setState(() => _error = '$error');
      }
    }
  }

  Future<void> _afterUnlock() async {
    final pending = _pending;
    final session = _session;
    if (pending == null || session == null) {
      await _cancel();
      return;
    }
    if (pending.mode == 'save') {
      final update = pending.kind == 'login'
          ? rust.autofillSaveWouldUpdate(
              sessionId: session,
              package: pending.package,
              certSha256: pending.cert,
              host: pending.host,
              username: pending.username,
            )
          : false;
      if (!mounted) {
        return;
      }
      setState(() {
        _update = update;
        _step = 'save';
      });
      return;
    }
    if (pending.kind == 'card' || pending.kind == 'identity') {
      final lookup = rust.lookupAutofillCategory(
        sessionId: session,
        category: pending.kind,
      );
      await _offerChoices(lookup);
      return;
    }
    final lookup = rust.lookupAutofill(
      sessionId: session,
      package: pending.package,
      certSha256: pending.cert,
      host: pending.host,
    );
    if (lookup.status == 'signer_changed') {
      if (!mounted) {
        return;
      }
      setState(() => _step = 'signer');
      return;
    }
    await _offerChoices(lookup);
  }

  Future<void> _offerChoices(rust.FillLookup lookup) async {
    if (lookup.status == 'signer_changed') {
      if (!mounted) {
        return;
      }
      setState(() => _step = 'signer');
      return;
    }
    if (lookup.ids.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() => _step = 'empty');
      return;
    }
    final choices = [
      for (var i = 0; i < lookup.ids.length; i++)
        AutofillLoginChoice(
          id: lookup.ids[i],
          title: i < lookup.titles.length ? lookup.titles[i] : '',
          username: i < lookup.usernames.length ? lookup.usernames[i] : '',
        ),
    ];
    if (choices.length == 1) {
      await _fill(choices.first);
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _choices = choices;
      _step = 'pick';
    });
  }

  Future<void> _fill(AutofillLoginChoice choice) async {
    final session = _session;
    final pending = _pending;
    if (session == null) {
      return;
    }
    if (pending?.kind == 'card' || pending?.kind == 'identity') {
      final fields = rust.autofillItemFields(
        sessionId: session,
        itemId: choice.id,
      );
      final mapped = <String, String>{
        for (var i = 0; i < fields.keys.length; i++)
          fields.keys[i]: i < fields.values.length ? fields.values[i] : '',
      };
      await autofillChannel.invokeMethod<void>('finishFillFields', {
        'fields': mapped,
      });
      return;
    }
    final secret = rust.autofillCredential(
      sessionId: session,
      itemId: choice.id,
    );
    final settings = await SettingsStore.load();
    if (settings.autofillFillTotp) {
      final fields = rust.autofillItemFields(
        sessionId: session,
        itemId: choice.id,
      );
      final mapped = <String, String>{
        'username': secret.username,
        'password': secret.password,
        for (var i = 0; i < fields.keys.length; i++)
          fields.keys[i]: i < fields.values.length ? fields.values[i] : '',
      };
      await autofillChannel.invokeMethod<void>('finishFillFields', {
        'fields': mapped,
      });
    } else {
      await autofillChannel.invokeMethod<void>('finishFill', {
        'username': secret.username,
        'password': secret.password,
      });
    }
    await _copyAutofillTotp(session, choice.id);
  }

  Future<void> _copyAutofillTotp(BigInt session, String itemId) async {
    try {
      final settings = await SettingsStore.load();
      if (!settings.autoCopyTotp) {
        return;
      }
      final totpSecret = rust.readSecret(
        sessionId: session,
        id: itemId,
        key: 'totp',
      );
      if (totpSecret.isEmpty) {
        return;
      }
      final code = rust
          .totpNow(
            secret: totpSecret,
            unixSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          )
          .code;
      const channel = MethodChannel('app.keyvault/clipboard');
      try {
        await channel.invokeMethod<void>('setSensitive', {'text': code});
      } catch (_) {
        await Clipboard.setData(ClipboardData(text: code));
      }
    } catch (_) {}
  }

  Future<void> _confirmSave() async {
    final pending = _pending;
    final session = _session;
    if (pending == null || session == null) {
      return;
    }
    if (pending.kind == 'card') {
      rust.commitAutofillCard(
        sessionId: session,
        title: pending.title,
        holder: pending.holder,
        number: pending.number,
        expiry: pending.expiry,
        cvv: pending.cvv,
      );
    } else if (pending.kind == 'identity') {
      rust.commitAutofillIdentity(
        sessionId: session,
        title: pending.title,
        name: pending.name,
        email: pending.email,
        phone: pending.phone,
        address: pending.address,
      );
    } else {
      rust.commitAutofillSave(
        sessionId: session,
        package: pending.package,
        certSha256: pending.cert,
        host: pending.host,
        title: pending.title,
        username: pending.username,
        password: pending.password,
      );
    }
    await autofillChannel.invokeMethod<void>('finishSave');
  }

  Future<void> _trust(String password) async {
    if (password.isEmpty) {
      setState(() => _askingTrust = true);
      return;
    }
    final pending = _pending;
    final session = _session;
    if (pending == null || session == null) {
      return;
    }
    final clock = await AttemptSample.now();
    try {
      await rust.trustAppSignature(
        sessionId: session,
        package: pending.package,
        newCert: pending.cert,
        password: password,
        wallMs: clock.wallMs,
        elapsedMs: clock.elapsedMs,
        bootCount: clock.bootCount,
      );
      _error = null;
      await _afterUnlock();
    } catch (error) {
      if (mounted) {
        setState(() => _error = '$error');
      }
    }
  }

  Future<void> _cancel() async {
    try {
      await autofillChannel.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  String? _message(AppLocalizations l10n) {
    final token = _error ?? '';
    if (token.contains('wrong_password')) {
      return l10n.wrongPassword;
    }
    if (token.contains('locked_out')) {
      return l10n.wrongPassword;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _message(l10n);
    return switch (_step) {
      'unlock' => AutofillUnlockPage(
        onFingerprint: widget.biometricEnabled
            ? () => unawaited(_fingerprint())
            : null,
        onPassword: (value) => unawaited(_password(value)),
        error: error,
      ),
      'pick' => AutofillPickPage(
        choices: _choices,
        onPick: (choice) => unawaited(_fill(choice)),
      ),
      'save' => AutofillSavePage(
        update: _update,
        title: _pending?.title.isNotEmpty == true
            ? _pending!.title
            : (_pending?.host ?? ''),
        username: _pending?.kind == 'card'
            ? _maskedCardNumber(_pending?.number ?? '')
            : _pending?.kind == 'identity'
            ? ((_pending?.email.isNotEmpty == true)
                  ? _pending!.email
                  : (_pending?.name ?? ''))
            : (_pending?.username ?? ''),
        onConfirm: () => unawaited(_confirmSave()),
        onCancel: () => unawaited(_cancel()),
      ),
      'signer' => AutofillSignerPage(
        askingPassword: _askingTrust,
        error: error,
        onDontFill: () => unawaited(_cancel()),
        onTrust: (value) => unawaited(_trust(value)),
      ),
      'empty' => Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.autofillNoMatch, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => unawaited(_cancel()),
                  child: Text(l10n.autofillDontFill),
                ),
              ],
            ),
          ),
        ),
      ),
      _ => const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

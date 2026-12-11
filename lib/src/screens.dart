import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class CreateVaultScreen extends StatefulWidget {
  const CreateVaultScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<CreateVaultScreen> createState() => _CreateVaultScreenState();
}

class _CreateVaultScreenState extends State<CreateVaultScreen> {
  late final TextEditingController _password;
  late final TextEditingController _confirm;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final prefill = widget.controller.prefillPassword ?? '';
    _password = TextEditingController(text: prefill);
    _confirm = TextEditingController(text: prefill);
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final score = _password.text.isEmpty ? 0 : controller.strength(_password.text);
    final min = controller.core.minMasterLength;
    final longEnough = _password.text.characters.length >= min;
    final matches = _password.text == _confirm.text;
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 32, 24, 24),
            children: [
              Text(kAppName, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(l10n.createVaultTitle, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(l10n.createVaultBody),
              const SizedBox(height: 24),
              TextField(
                controller: _password,
                obscureText: _obscure,
                autofocus: controller.prefillPassword == null,
                decoration: InputDecoration(
                  labelText: l10n.masterPassword,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              StrengthMeter(
                score: score,
                label: strengthLabel(l10n, _password.text, score),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                decoration: InputDecoration(labelText: l10n.confirmPassword),
                onChanged: (_) => setState(() {}),
              ),
              if (!matches && _confirm.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(l10n.passwordsDoNotMatch),
                ),
              if (controller.errorToken != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(explainToken(l10n, controller.errorToken, min)),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: controller.busy || !longEnough || !matches
                    ? null
                    : () => controller.createVault(_password.text, _confirm.text),
                child: Text(controller.busy ? l10n.working : l10n.createVaultButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 48, 24, 24),
            children: [
              Text(kAppName, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(l10n.unlockTitle, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(l10n.unlockBody),
              const SizedBox(height: 24),
              TextField(
                controller: _password,
                obscureText: _obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.masterPassword,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                onSubmitted: (_) => controller.unlock(_password.text),
              ),
              if (controller.errorToken != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 12),
                  child: Text(
                    explainToken(l10n, controller.errorToken, controller.core.minMasterLength),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: controller.busy ? null : () => controller.unlock(_password.text),
                child: Text(controller.busy ? l10n.working : l10n.unlockButton),
              ),
              if (controller.settings.biometricEnabled) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: controller.busy
                      ? null
                      : () => controller.unlockWithBiometrics(
                          title: kAppName,
                          reason: l10n.biometricReason(kAppName),
                          cancel: l10n.cancel,
                        ),
                  icon: const Icon(Icons.fingerprint),
                  label: Text(l10n.biometricUnlock),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LoginListScreen extends StatelessWidget {
  const LoginListScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.logins;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              labelText: l10n.searchLabel,
              hintText: l10n.searchHint,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: controller.search,
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text(controller.query.isEmpty ? l10n.noLogins : l10n.noMatches))
              : ListView.separated(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 88),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    return ListTile(
                      title: Text(row.title, maxLines: 3, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        row.username.isEmpty ? row.url : row.username,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: row.hasTotp
                          ? Tooltip(message: l10n.hasTotp, child: const Icon(Icons.timer_outlined))
                          : null,
                      onTap: () => controller.openLogin(row.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class LoginDetailScreen extends StatefulWidget {
  const LoginDetailScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<LoginDetailScreen> createState() => _LoginDetailScreenState();
}

class _LoginDetailScreenState extends State<LoginDetailScreen> {
  bool _show = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final detail = controller.readOpenLogin();
    if (detail == null) {
      return const SizedBox.shrink();
    }
    TotpView? totp;
    final secret = detail.totp;
    if (secret != null && secret.isNotEmpty) {
      totp = controller.totp(secret);
    }
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(l10n.loginDetails, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        _Field(label: l10n.fieldTitle, value: detail.title),
        _Field(
          label: l10n.username,
          value: detail.username,
          copyTooltip: l10n.copyUsername,
          onCopy: () => _copy(context, detail.username),
        ),
        _Field(
          label: l10n.password,
          value: _show ? detail.password : '•' * detail.password.length.clamp(8, 24),
          copyTooltip: l10n.copyPassword,
          onCopy: () => _copy(context, detail.password),
          trailing: IconButton(
            tooltip: _show ? l10n.hidePassword : l10n.showPassword,
            onPressed: () => setState(() => _show = !_show),
            icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
          ),
        ),
        _Field(label: l10n.url, value: detail.url),
        _Field(label: l10n.notes, value: detail.notes),
        if (totp != null) ...[
          const SizedBox(height: 16),
          Text(l10n.totpCode, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            totp.code,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(letterSpacing: 6),
          ),
          const SizedBox(height: 8),
          Text(l10n.totpRemaining(totp.secondsRemaining)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: totp.period == 0 ? 0 : totp.secondsRemaining / totp.period,
          ),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => controller.beginEdit(id: detail.id),
                child: Text(l10n.editLogin),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonal(
                onPressed: () => _confirmDelete(context),
                child: Text(l10n.deleteLogin),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context, String value) async {
    await widget.controller.copy(value);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copied)),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTitle),
        content: Text(l10n.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.deleteLogin)),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.deleteOpenLogin();
    }
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    this.onCopy,
    this.copyTooltip,
    this.trailing,
  });

  final String label;
  final String value;
  final VoidCallback? onCopy;
  final String? copyTooltip;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                SelectableText(value.isEmpty ? '—' : value),
              ],
            ),
          ),
          ?trailing,
          if (onCopy != null)
            IconButton(
              tooltip: copyTooltip,
              onPressed: value.isEmpty ? null : onCopy,
              icon: const Icon(Icons.copy),
            ),
        ],
      ),
    );
  }
}

class LoginEditScreen extends StatefulWidget {
  const LoginEditScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<LoginEditScreen> createState() => _LoginEditScreenState();
}

class _LoginEditScreenState extends State<LoginEditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _url;
  late final TextEditingController _notes;
  late final TextEditingController _totp;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final existing = widget.controller.openLoginId == null
        ? null
        : widget.controller.readOpenLogin();
    _title = TextEditingController(text: existing?.title ?? '');
    _username = TextEditingController(text: existing?.username ?? '');
    _password = TextEditingController(
      text: existing?.password ?? widget.controller.generatedDraft ?? '',
    );
    _url = TextEditingController(text: existing?.url ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    _totp = TextEditingController(text: existing?.totp ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _url.dispose();
    _notes.dispose();
    _totp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(
          controller.openLoginId == null ? l10n.addLogin : l10n.editLogin,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: InputDecoration(labelText: l10n.fieldTitle)),
        TextField(controller: _username, decoration: InputDecoration(labelText: l10n.username)),
        TextField(
          controller: _password,
          obscureText: _obscure,
          decoration: InputDecoration(
            labelText: l10n.password,
            suffixIcon: IconButton(
              tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
        ),
        TextField(controller: _url, decoration: InputDecoration(labelText: l10n.url)),
        TextField(
          controller: _notes,
          decoration: InputDecoration(labelText: l10n.notes),
          minLines: 2,
          maxLines: 6,
        ),
        TextField(
          controller: _totp,
          decoration: InputDecoration(labelText: l10n.totpSecret),
        ),
        if (controller.errorToken != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 8),
            child: Text(
              explainToken(l10n, controller.errorToken, controller.core.minMasterLength),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            if (_title.text.trim().isEmpty) {
              controller.errorToken = 'title_required';
              setState(() {});
              return;
            }
            controller.saveLogin(
              LoginInput(
                id: controller.openLoginId,
                title: _title.text.trim(),
                username: _username.text,
                password: _password.text,
                url: _url.text.trim(),
                notes: _notes.text,
                totp: _totp.text.trim().isEmpty ? null : _totp.text.trim(),
              ),
            );
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  bool _passphrase = false;
  double _length = 20;
  double _words = 6;
  bool _lower = true;
  bool _upper = true;
  bool _digits = true;
  bool _symbols = true;
  bool _ambiguous = true;
  final _separator = TextEditingController(text: '-');
  String _value = '';

  @override
  void initState() {
    super.initState();
    _value = widget.controller.generatedDraft ?? '';
    if (_value.isEmpty) {
      _generate();
    }
  }

  @override
  void dispose() {
    _separator.dispose();
    super.dispose();
  }

  void _generate() {
    final controller = widget.controller;
    setState(() {
      _value = _passphrase
          ? controller.generatePassphrase(_words.round(), _separator.text)
          : controller.generatePassword(
              PasswordRequest(
                length: _length.round(),
                lower: _lower,
                upper: _upper,
                digits: _digits,
                symbols: _symbols,
                excludeAmbiguous: _ambiguous,
              ),
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(l10n.passwordMode)),
            ButtonSegment(value: true, label: Text(l10n.passphraseMode)),
          ],
          selected: {_passphrase},
          onSelectionChanged: (value) {
            setState(() => _passphrase = value.first);
            _generate();
          },
        ),
        const SizedBox(height: 16),
        if (_passphrase) ...[
          Text('${l10n.wordCount}: ${_words.round()}'),
          Slider(
            value: _words,
            min: 4,
            max: 12,
            divisions: 8,
            label: '${_words.round()}',
            onChanged: (value) => setState(() => _words = value),
            onChangeEnd: (_) => _generate(),
          ),
          TextField(
            controller: _separator,
            decoration: InputDecoration(labelText: l10n.separator),
            onSubmitted: (_) => _generate(),
          ),
        ] else ...[
          Text('${l10n.lengthLabel}: ${_length.round()}'),
          Slider(
            value: _length,
            min: 8,
            max: 64,
            divisions: 56,
            label: '${_length.round()}',
            onChanged: (value) => setState(() => _length = value),
            onChangeEnd: (_) => _generate(),
          ),
          CheckboxListTile(
            value: _lower,
            onChanged: (value) => setState(() => _lower = value ?? false),
            title: Text(l10n.lowercase),
            contentPadding: EdgeInsets.zero,
          ),
          CheckboxListTile(
            value: _upper,
            onChanged: (value) => setState(() => _upper = value ?? false),
            title: Text(l10n.uppercase),
            contentPadding: EdgeInsets.zero,
          ),
          CheckboxListTile(
            value: _digits,
            onChanged: (value) => setState(() => _digits = value ?? false),
            title: Text(l10n.digits),
            contentPadding: EdgeInsets.zero,
          ),
          CheckboxListTile(
            value: _symbols,
            onChanged: (value) => setState(() => _symbols = value ?? false),
            title: Text(l10n.symbols),
            contentPadding: EdgeInsets.zero,
          ),
          CheckboxListTile(
            value: _ambiguous,
            onChanged: (value) => setState(() => _ambiguous = value ?? false),
            title: Text(l10n.excludeAmbiguous),
            contentPadding: EdgeInsets.zero,
          ),
        ],
        const SizedBox(height: 8),
        Text(l10n.generatedValue, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SelectableText(_value, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        FilledButton(onPressed: _generate, child: Text(l10n.generate)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _value.isEmpty
              ? null
              : () => widget.controller.beginEdit(password: _value),
          child: Text(l10n.useInNewLogin),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _value.isEmpty
              ? null
              : () async {
                  await widget.controller.copy(_value);
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.copied)),
                  );
                },
          child: Text(l10n.copyPassword),
        ),
      ],
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = controller.settings;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(l10n.sectionSecurity, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: settings.autoLockSeconds,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.autoLock,
            helperText: l10n.autoLockHelp,
            helperMaxLines: 4,
          ),
          items: [
            for (final seconds in SettingsStore.timeouts)
              DropdownMenuItem(value: seconds, child: Text(_timeoutLabel(l10n, seconds))),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.setAutoLock(value);
            }
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.biometric),
          subtitle: Text(l10n.biometricHelp),
          value: settings.biometricEnabled,
          onChanged: (value) => controller.setBiometric(
            enabled: value,
            title: kAppName,
            reason: l10n.biometricReason(kAppName),
            cancel: l10n.cancel,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _changePassword(context),
          child: Text(l10n.changeMasterPassword),
        ),
        const SizedBox(height: 24),
        Text(l10n.sectionVault, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => _export(context), child: Text(l10n.exportBackup)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => _import(context), child: Text(l10n.importBackup)),
        const SizedBox(height: 24),
        Text(l10n.sectionGeneral, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: settings.languageCode,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.language),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.languageSystem)),
            DropdownMenuItem(value: 'en', child: Text(l10n.languageEnglish)),
            DropdownMenuItem(value: 'ko', child: Text(l10n.languageKorean)),
          ],
          onChanged: controller.setLanguage,
        ),
        if (controller.errorToken != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 12),
            child: Text(
              explainToken(l10n, controller.errorToken, controller.core.minMasterLength),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton.tonal(onPressed: controller.lock, child: Text(l10n.lockNow)),
      ],
    );
  }

  String _timeoutLabel(AppLocalizations l10n, int seconds) {
    return switch (seconds) {
      30 => l10n.seconds30,
      60 => l10n.minute1,
      300 => l10n.minutes5,
      900 => l10n.minutes15,
      1800 => l10n.minutes30,
      _ => l10n.hour1,
    };
  }

  Future<void> _changePassword(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final next = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.changeMasterPassword),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: next,
              obscureText: true,
              decoration: InputDecoration(labelText: l10n.newMasterPassword),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              decoration: InputDecoration(labelText: l10n.confirmPassword),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.save)),
        ],
      ),
    );
    if (ok == true) {
      await controller.changeMasterPassword(next.text, confirm.text);
    }
    next.dispose();
    confirm.dispose();
  }

  Future<void> _export(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final tmp = File('${Directory.systemTemp.path}/keyvault-export.keyvault');
    await controller.exportTo(tmp.path);
    if (!tmp.existsSync()) {
      return;
    }
    final bytes = await tmp.readAsBytes();
    await FilePicker.saveFile(
      dialogTitle: l10n.exportBackup,
      fileName: 'keyvault-backup.keyvault',
      bytes: bytes,
    );
    await tmp.delete();
  }

  Future<void> _import(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.importConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.replace)),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final picked = await FilePicker.pickFile(dialogTitle: l10n.importBackup);
    if (picked == null) {
      return;
    }
    var path = picked.path;
    File? temp;
    if (path == null || path.isEmpty) {
      temp = File('${Directory.systemTemp.path}/keyvault-import.keyvault');
      await temp.writeAsBytes(await picked.readAsBytes());
      path = temp.path;
    }
    if (path.isEmpty) {
      return;
    }
    await controller.importFrom(path);
    if (temp != null && temp.existsSync()) {
      await temp.delete();
    }
  }
}

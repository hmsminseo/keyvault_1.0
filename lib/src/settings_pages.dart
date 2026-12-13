import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/breach_prompt.dart';
import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/sharing_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class SettingsMenu extends StatelessWidget {
  const SettingsMenu({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = [
      (SettingsPage.general, l10n.settingsGeneral, Icons.tune),
      (SettingsPage.security, l10n.settingsSecurity, Icons.lock_outline),
      (SettingsPage.autofill, l10n.settingsAutofill, Icons.password),
      (SettingsPage.sync, l10n.settingsSync, Icons.sync),
      (SettingsPage.advanced, l10n.settingsAdvanced, Icons.build_outlined),
      (SettingsPage.about, l10n.settingsAbout, Icons.info_outline),
    ];
    return GlassPanel(
      blur: false,
      child: ListView(
        children: [
          for (final row in rows)
            ListTile(
              leading: Icon(row.$3),
              title: Text(row.$2),
              trailing: Icon(_settingsForward(context)),
              onTap: () => controller.openSettings(row.$1),
            ),
        ],
      ),
    );
  }
}

class SettingsPageBody extends StatelessWidget {
  const SettingsPageBody({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (controller.settingsPage) {
      SettingsPage.general => _general(context, l10n),
      SettingsPage.security => _security(context, l10n),
      SettingsPage.autofill => _autofill(context, l10n),
      SettingsPage.sync => _sync(context, l10n),
      SettingsPage.advanced => _advanced(context, l10n),
      SettingsPage.about => _about(context, l10n),
      SettingsPage.sharing => SharingPage(controller: controller),
      null => const SizedBox.shrink(),
    };
  }

  Widget _general(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    return ListView(
      padding: _pagePadding(context),
      children: [
        _label(context, l10n.theme),
        DropdownButtonFormField<AppThemeChoice>(
          initialValue: settings.theme,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.theme),
          items: [
            DropdownMenuItem(
              value: AppThemeChoice.dark,
              child: Text(l10n.themeDark),
            ),
            DropdownMenuItem(
              value: AppThemeChoice.light,
              child: Text(l10n.themeLight),
            ),
            DropdownMenuItem(
              value: AppThemeChoice.system,
              child: Text(l10n.themeSystem),
            ),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.setTheme(value);
            }
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.themeGlass),
          subtitle: Text(l10n.themeGlassHelp),
          value: settings.liquidGlass,
          onChanged: controller.setLiquidGlass,
        ),
        Semantics(
          label: l10n.reduceTransparency,
          hint: l10n.reduceTransparencyHelp,
          toggled: settings.reduceTransparency,
          enabled: true,
          onTap: () =>
              controller.setReduceTransparency(!settings.reduceTransparency),
          child: ExcludeSemantics(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.reduceTransparency),
              value: settings.reduceTransparency,
              onChanged: controller.setReduceTransparency,
            ),
          ),
        ),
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.unlockSound),
          value: settings.unlockSound,
          onChanged: controller.setUnlockSound,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.showItemCounts),
          value: settings.showItemCounts,
          onChanged: controller.setShowItemCounts,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.showSubtitles),
          value: settings.showSubtitles,
          onChanged: controller.setShowSubtitles,
        ),
      ],
    );
  }

  Widget _security(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    return ListView(
      padding: _pagePadding(context),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.changeMasterPassword),
          subtitle: Text(l10n.changeMasterPasswordHelp),
          trailing: Icon(_settingsForward(context)),
          onTap: () => _changePassword(context),
        ),
        _section(context, l10n.autoLock),
        DropdownButtonFormField<int>(
          initialValue: _knownTimeout(settings.autoLockSeconds),
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.lockAfter),
          items: [
            for (final seconds in SettingsStore.timeouts)
              DropdownMenuItem(
                value: seconds,
                child: Text(_timeoutLabel(l10n, seconds)),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.setAutoLock(value);
            }
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.lockOnLeave),
          value: settings.lockOnLeave,
          onChanged: controller.setLockOnLeave,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.biometric),
          value: settings.biometricEnabled,
          onChanged: (value) => controller.setBiometric(
            enabled: value,
            title: kAppName,
            reason: l10n.biometricReason(kAppName),
            cancel: l10n.cancel,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            l10n.autoLockNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        _section(context, l10n.displayHeading),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.hideSensitive),
          value: settings.hideSensitiveFields,
          onChanged: controller.setHideSensitiveFields,
        ),
        _section(context, l10n.clipboardHeading),
        DropdownButtonFormField<int>(
          initialValue: _knownClipboard(settings.clipboardClearSeconds),
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.clearClipboard),
          items: [
            for (final seconds in SettingsStore.clipboardTimeouts)
              DropdownMenuItem(
                value: seconds,
                child: Text(_clipboardLabel(l10n, seconds)),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.setClipboardClear(value);
            }
          },
        ),
        if (controller.errorToken != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 12),
            child: Text(
              explainToken(
                l10n,
                controller.errorToken,
                controller.core.minMasterLength,
              ),
            ),
          ),
      ],
    );
  }

  Widget _autofill(BuildContext context, AppLocalizations l10n) {
    return ListView(
      padding: _pagePadding(context),
      children: [
        Text(l10n.autofillIntro),
        const SizedBox(height: 12),
        const AutofillServiceRow(),
        const SizedBox(height: 8),
        _soon(context, l10n, l10n.passkeys, l10n.passkeysHelp),
        _soon(context, l10n, l10n.autoCopyTotp, l10n.autoCopyTotpHelp),
        _soon(
          context,
          l10n,
          l10n.autofillAccessibility,
          l10n.autofillAccessibilityHelp,
        ),
        _soon(
          context,
          l10n,
          l10n.autofillExactMatch,
          l10n.autofillExactMatchHelp,
        ),
        _soon(
          context,
          l10n,
          l10n.fillTotpAutomatically,
          l10n.fillTotpAutomaticallyHelp,
        ),
      ],
    );
  }

  Widget _sync(BuildContext context, AppLocalizations l10n) {
    return ListView(
      padding: _pagePadding(context),
      children: [
        _soon(context, l10n, l10n.driveSync, l10n.driveSyncHelp),
        _soon(context, l10n, l10n.wifiSync, l10n.wifiSyncHelp),
        _soon(context, l10n, l10n.driveRestore, l10n.driveRestoreHelp),
      ],
    );
  }

  Widget _advanced(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    final age = settings.auditMaxAgeDays;
    final chosen = [90, 180, 365].contains(age) ? age : 180;
    return ListView(
      padding: _pagePadding(context),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.backup),
          subtitle: Text(l10n.backupHelp),
          trailing: Icon(_settingsForward(context)),
          onTap: () => _export(context),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.sharingKeys),
          subtitle: Text(l10n.sharingKeysHelp),
          trailing: Icon(_settingsForward(context)),
          onTap: controller.openSharing,
        ),
        const KeystoreLine(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.lockNow),
          trailing: Icon(_settingsForward(context)),
          onTap: controller.lock,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.checkCompromised),
          subtitle: Text(l10n.checkCompromisedHelp),
          trailing: Icon(_settingsForward(context)),
          onTap: () => _checkBreaches(context),
        ),
        _soon(context, l10n, l10n.desktopApp, l10n.desktopAppHelp),
        _soon(context, l10n, l10n.browserExtension, l10n.browserExtensionHelp),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.allowScreenshots),
          value: settings.allowScreenshots,
          onChanged: controller.setAllowScreenshots,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            l10n.eraseEverything,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          onTap: () => _erase(context),
        ),
        if (controller.errorToken != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 12),
            child: Text(
              explainToken(
                l10n,
                controller.errorToken,
                controller.core.minMasterLength,
              ),
            ),
          ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          initialValue: chosen,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.auditAge,
            helperText: l10n.auditAgeHelp,
            helperMaxLines: 3,
          ),
          items: [
            for (final days in [90, 180, 365])
              DropdownMenuItem(
                value: days,
                child: Text(l10n.auditAgeDays(days)),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              controller.setAuditAge(value);
            }
          },
        ),
      ],
    );
  }

  Widget _about(BuildContext context, AppLocalizations l10n) {
    return ListView(
      padding: _pagePadding(context),
      children: [
        const SizedBox(height: 8),
        const Center(child: Mh2Mark(height: 64, freezeAt: 1)),
        const SizedBox(height: 16),
        Center(child: Text(l10n.aboutVersion(kAppVersion))),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.releaseNotes),
          trailing: Icon(_settingsForward(context)),
          onTap: () => _note(context, l10n.releaseNotes, l10n.releaseNotesBody),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.openSourceLicences),
          trailing: Icon(_settingsForward(context)),
          onTap: () => showLicensePage(
            context: context,
            applicationName: kAppName,
            applicationVersion: kAppVersion,
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.privacyPolicy),
          trailing: Icon(_settingsForward(context)),
          onTap: () =>
              _note(context, l10n.privacyPolicy, l10n.privacyPolicyBody),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.termsOfUse),
          trailing: Icon(_settingsForward(context)),
          onTap: () => _note(context, l10n.termsOfUse, l10n.termsBody),
        ),
      ],
    );
  }

  Widget _soon(
    BuildContext context,
    AppLocalizations l10n,
    String title,
    String help,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: false,
      onTap: null,
      title: Text(title),
      subtitle: Text(help),
      trailing: Text(l10n.comingSoon),
    );
  }

  Widget _section(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  int _knownTimeout(int seconds) {
    return SettingsStore.timeouts.contains(seconds) ? seconds : 60;
  }

  int _knownClipboard(int seconds) {
    return SettingsStore.clipboardTimeouts.contains(seconds) ? seconds : 30;
  }

  String _timeoutLabel(AppLocalizations l10n, int seconds) {
    return switch (seconds) {
      0 => l10n.lockImmediately,
      30 => l10n.seconds30,
      60 => l10n.minute1,
      300 => l10n.minutes5,
      900 => l10n.minutes15,
      _ => l10n.minute1,
    };
  }

  String _clipboardLabel(AppLocalizations l10n, int seconds) {
    return switch (seconds) {
      15 => l10n.seconds15,
      30 => l10n.seconds30,
      60 => l10n.minute1,
      _ => l10n.clipboardNever,
    };
  }

  Future<void> _changePassword(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final next = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.changeMasterPassword),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: next,
              obscureText: true,
              enableIMEPersonalizedLearning: false,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              decoration: InputDecoration(labelText: l10n.newMasterPassword),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              enableIMEPersonalizedLearning: false,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              decoration: InputDecoration(labelText: l10n.confirmPassword),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final password = next.text;
      final acceptable =
          password == confirm.text &&
          password.characters.length >= controller.core.minMasterLength &&
          !repeatedPassword(password) &&
          controller.strength(password) >= 3;
      if (acceptable) {
        final choice = await offerBreachCheck(context);
        if (!context.mounted || choice == null) {
          next.dispose();
          confirm.dispose();
          return;
        }
        if (choice) {
          try {
            final count = await controller.core.breachCount(password);
            if (count > 0) {
              controller.showError('breached_password');
              next.dispose();
              confirm.dispose();
              return;
            }
          } catch (_) {
            controller.showError('breach_unavailable');
            next.dispose();
            confirm.dispose();
            return;
          }
        }
      }
      await controller.changeMasterPassword(password, confirm.text);
    }
    next.dispose();
    confirm.dispose();
  }

  Future<void> _checkBreaches(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final id = controller.sessionId;
    if (id == null) {
      return;
    }
    List<String> titles;
    try {
      titles = await controller.core.breachedItemTitles(id);
    } catch (_) {
      controller.showError('breach_unavailable');
      return;
    }
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.breachResultsTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titles.isEmpty
                  ? l10n.breachResultsNone
                  : l10n.breachResultsCount(titles.length),
            ),
            for (final title in titles) ...[
              const SizedBox(height: 8),
              Text(title),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.done),
          ),
        ],
      ),
    );
  }

  Future<void> _erase(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.eraseConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.eraseConfirmBody),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              enableIMEPersonalizedLearning: false,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              decoration: InputDecoration(labelText: l10n.erasePassword),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              l10n.eraseAction,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.eraseEverything(password.text);
    }
    password.dispose();
  }

  Future<void> _note(BuildContext context, String title, String body) async {
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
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
    if (tmp.existsSync()) {
      await tmp.delete();
    }
  }
}

EdgeInsets _pagePadding(BuildContext context) {
  final media = MediaQuery.of(context);
  return EdgeInsets.fromLTRB(
    16,
    16,
    16,
    16 + media.padding.bottom + media.viewInsets.bottom,
  );
}

IconData _settingsForward(BuildContext context) {
  return Directionality.of(context) == TextDirection.rtl
      ? Icons.chevron_left
      : Icons.chevron_right;
}

/// Opens Android's autofill picker and shows whether Keyvault is the service.
class AutofillServiceRow extends StatefulWidget {
  const AutofillServiceRow({super.key});

  @override
  State<AutofillServiceRow> createState() => _AutofillServiceRowState();
}

class _AutofillServiceRowState extends State<AutofillServiceRow>
    with WidgetsBindingObserver {
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final enabled = await autofillChannel.invokeMethod<bool>('status');
      if (mounted) {
        setState(() => _enabled = enabled == true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _enabled = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return GlassPanel(
      radius: 20,
      blur: true,
      fill: light ? const Color(0xF7FFFFFF) : null,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: ListTile(
        tileColor: Colors.transparent,
        title: Text(l10n.autofillSetService),
        subtitle: Text(l10n.autofillSetServiceHelp),
        trailing: Text(
          _enabled ? l10n.autofillStatusOn : l10n.autofillStatusOff,
        ),
        onTap: () async {
          try {
            await autofillChannel.invokeMethod<void>('enable');
          } catch (_) {}
        },
      ),
    );
  }
}

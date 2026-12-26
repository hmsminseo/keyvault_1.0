import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/breach_prompt.dart';
import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/browser_extension_page.dart';
import 'package:keyvault/src/cloud_sync_page.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/folder_sync_page.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/passkey_channel.dart';
import 'package:keyvault/src/passkey_pages.dart';
import 'package:keyvault/src/security_pages.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/sharing_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/backup_pages.dart';
import 'package:keyvault/src/vault_features.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

class SettingsMenu extends StatelessWidget {
  const SettingsMenu({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final timeout = switch (controller.settings.autoLockSeconds) {
      0 => l10n.lockImmediately,
      30 => l10n.seconds30,
      300 => l10n.minutes5,
      900 => l10n.minutes15,
      _ => l10n.minute1,
    };
    final themeLabel = switch (controller.settings.theme) {
      AppThemeChoice.light => l10n.themeLight,
      AppThemeChoice.system => l10n.themeSystem,
      AppThemeChoice.dark => l10n.themeDark,
    };
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 96),
      children: [
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              const Icon(Icons.shield_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kAppName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      l10n.vaultEncryptedOnDevice(controller.items.length),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: controller.lock,
                icon: const Icon(Icons.lock_outline, size: 18),
                label: Text(l10n.lockNowShort),
              ),
            ],
          ),
        ),
        KvSectionLabel(l10n.sectionSecurity),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.lock_outline,
              title: l10n.settingsSecurity,
              subtitle: l10n.securityValue(timeout),
              onTap: () => controller.openSettings(SettingsPage.security),
            ),
            if (!isDesktopOs)
              KvSettingsRow(
                icon: Icons.password,
                title: l10n.settingsAutofill,
                subtitle: l10n.autofillOffHelp,
                helpTitle: l10n.helpAutofillTitle,
                helpBody: l10n.helpAutofillBody,
                trailing: StatusPill(
                  label: l10n.autofillStatusOff,
                  tone: StatusTone.warn,
                  icon: Icons.warning_amber_rounded,
                ),
                onTap: () => controller.openSettings(SettingsPage.autofill),
              ),
          ],
        ),
        KvSectionLabel(l10n.sectionVault),
        KvGroup(
          children: [
            KvSettingsRow(
              key: const Key('setting-vaults'),
              icon: Icons.lock_outline,
              title: l10n.vaultSwitcher,
              subtitle: l10n.vaultSettingsSubtitle,
              helpTitle: l10n.helpVaultsTitle,
              helpBody: l10n.helpVaultsBody,
              onTap: () => controller.openSettings(SettingsPage.vaults),
            ),
            KvSettingsRow(
              icon: Icons.sync,
              title: l10n.settingsSync,
              subtitle: controller.cloudProvider.isEmpty
                  ? l10n.cloudStatusNotConfigured
                  : l10n.cloudStatusSynced,
              helpTitle: l10n.cloudSyncHelpTitle,
              helpBody: l10n.cloudSyncHelpBody,
              onTap: () => controller.openSettings(SettingsPage.sync),
            ),
            KvSettingsRow(
              icon: Icons.file_download_outlined,
              title: l10n.importFromApp,
              subtitle: l10n.importFromAppHelp,
              onTap: () =>
                  controller.openSettings(SettingsPage.importPasswords),
            ),
            KvSettingsRow(
              key: const Key('setting-backup-kit'),
              icon: Icons.inventory_2_outlined,
              title: l10n.backupKitTitle,
              subtitle: l10n.backupKitSubtitle,
              helpTitle: l10n.helpBackupKitTitle,
              helpBody: l10n.helpBackupKitBody,
              onTap: () => controller.openSettings(SettingsPage.backupKit),
            ),
            KvSettingsRow(
              icon: Icons.ios_share,
              title: l10n.sharingKeys,
              subtitle: l10n.sharingContactsCount(
                controller.sharingContacts.length,
              ),
              helpTitle: l10n.helpSharingKeysTitle,
              helpBody: l10n.helpSharingKeysBody,
              onTap: controller.openSharing,
            ),
            KvSettingsRow(
              icon: Icons.build_outlined,
              title: l10n.settingsAdvanced,
              subtitle: l10n.advancedHelp,
              onTap: () => controller.openSettings(SettingsPage.advanced),
            ),
          ],
        ),
        KvSectionLabel(l10n.sectionGeneral),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.palette_outlined,
              title: l10n.appearance,
              subtitle: controller.settings.liquidGlass
                  ? '$themeLabel · ${l10n.themeGlass}'
                  : themeLabel,
              onTap: () => controller.openSettings(SettingsPage.general),
            ),
            KvSettingsRow(
              icon: Icons.language,
              title: l10n.language,
              subtitle: switch (controller.settings.languageCode) {
                'en' => l10n.languageEnglish,
                'ko' => l10n.languageKorean,
                _ => l10n.languageSystem,
              },
              onTap: () => _languageSheet(context, controller),
            ),
            KvSettingsRow(
              icon: Icons.info_outline,
              title: l10n.settingsAbout,
              subtitle: l10n.aboutHelp,
              onTap: () => controller.openSettings(SettingsPage.about),
            ),
          ],
        ),
        if (isDesktopOs) ...[
          KvSectionLabel(
            l10n.desktopSettingsTitle,
            key: const Key('settings-desktop-section'),
          ),
          KvGroup(
            children: [
              KvSettingsRow(
                key: const Key('setting-desktop'),
                icon: Icons.desktop_windows_outlined,
                title: l10n.desktopSettingsTitle,
                subtitle: l10n.desktopSettingsSubtitle,
                helpTitle: l10n.desktopSettingsHelpTitle,
                helpBody: l10n.desktopSettingsHelpBody,
                onTap: () => controller.openSettings(SettingsPage.desktop),
              ),
              KvSettingsRow(
                key: const Key('setting-browser-extension'),
                icon: Icons.extension_outlined,
                title: l10n.browserExtensionTitle,
                subtitle: l10n.browserExtensionSubtitle,
                helpTitle: l10n.browserExtensionHelpTitle,
                helpBody: l10n.browserExtensionHelpBody,
                onTap: () =>
                    controller.openSettings(SettingsPage.browserExtension),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

Future<void> _languageSheet(
  BuildContext context,
  VaultController controller,
) async {
  final l10n = AppLocalizations.of(context);
  await kvShowModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return GlassPanel(
        radius: 28,
        blur: true,
        overlay: true,
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            KvRadioRow(
              label: l10n.languageSystem,
              selected: controller.settings.languageCode == null,
              onTap: () {
                controller.setLanguage(null);
                Navigator.pop(context);
              },
            ),
            KvRadioRow(
              label: l10n.languageEnglish,
              selected: controller.settings.languageCode == 'en',
              onTap: () {
                controller.setLanguage('en');
                Navigator.pop(context);
              },
            ),
            KvRadioRow(
              label: l10n.languageKorean,
              selected: controller.settings.languageCode == 'ko',
              onTap: () {
                controller.setLanguage('ko');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      );
    },
  );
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
      SettingsPage.sync =>
        controller.restoreFolderPreview
            ? FolderSyncPage(controller: controller, restore: true)
            : CloudSyncPage(controller: controller),
      SettingsPage.advanced => _advanced(context, l10n),
      SettingsPage.about => _about(context, l10n),
      SettingsPage.sharing => SharingPage(controller: controller),
      SettingsPage.importPasswords => const SizedBox.shrink(),
      SettingsPage.backupKit => BackupKitPage(controller: controller),
      SettingsPage.desktop => _desktop(context, l10n),
      SettingsPage.browserExtension => BrowserExtensionPage(
        controller: controller,
      ),
      SettingsPage.vaults => VaultsSettingsPage(controller: controller),
      null => const SizedBox.shrink(),
    };
  }

  Widget _general(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    return ListView(
      padding: _pagePadding(context),
      children: [
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.theme, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<AppThemeChoice>(
                segments: [
                  ButtonSegment(
                    value: AppThemeChoice.dark,
                    label: Text(l10n.themeDark),
                    icon: const Icon(Icons.dark_mode_outlined),
                  ),
                  ButtonSegment(
                    value: AppThemeChoice.light,
                    label: Text(l10n.themeLight),
                    icon: const Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: AppThemeChoice.system,
                    label: Text(l10n.themeSystem),
                    icon: const Icon(Icons.brightness_auto_outlined),
                  ),
                ],
                selected: {settings.theme},
                onSelectionChanged: (value) => controller.setTheme(value.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KvGroup(
          children: [
            SwitchListTile(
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
              onTap: () => controller.setReduceTransparency(
                !settings.reduceTransparency,
              ),
              child: ExcludeSemantics(
                child: SwitchListTile(
                  title: Text(l10n.reduceTransparency),
                  value: settings.reduceTransparency,
                  onChanged: controller.setReduceTransparency,
                ),
              ),
            ),
          ],
        ),
        KvSectionLabel(l10n.displayHeading),
        KvGroup(
          children: [
            SwitchListTile(
              title: Text(l10n.showItemCounts),
              value: settings.showItemCounts,
              onChanged: controller.setShowItemCounts,
            ),
            SwitchListTile(
              title: Text(l10n.showSubtitles),
              value: settings.showSubtitles,
              onChanged: controller.setShowSubtitles,
            ),
            SwitchListTile(
              key: const Key('website-icons-toggle'),
              title: Text(l10n.websiteIcons),
              subtitle: Text(l10n.websiteIconsHelp),
              value: settings.websiteIcons,
              onChanged: controller.setWebsiteIcons,
            ),
            KvSettingsRow(
              key: const Key('clear-icon-cache'),
              title: l10n.clearIconCache,
              onTap: controller.clearIconCache,
            ),
            SwitchListTile(
              title: Text(l10n.unlockSound),
              value: settings.unlockSound,
              onChanged: controller.setUnlockSound,
            ),
          ],
        ),
        KvSectionLabel(l10n.swipeActionsTitle),
        KvGroup(
          children: [
            KvSettingsRow(
              key: const Key('setting-swipe-right'),
              icon: Icons.swipe_right_outlined,
              title: l10n.swipeRightAction,
              subtitle: _swipeActionLabel(l10n, settings.swipeRightAction),
              helpTitle: l10n.helpSwipeActionsTitle,
              helpBody: l10n.helpSwipeActionsBody,
              onTap: () => _pickSwipeAction(context, right: true),
            ),
            KvSettingsRow(
              key: const Key('setting-swipe-left'),
              icon: Icons.swipe_left_outlined,
              title: l10n.swipeLeftAction,
              subtitle: _swipeActionLabel(l10n, settings.swipeLeftAction),
              helpTitle: l10n.helpSwipeActionsTitle,
              helpBody: l10n.helpSwipeActionsBody,
              onTap: () => _pickSwipeAction(context, right: false),
            ),
          ],
        ),
      ],
    );
  }

  String _swipeActionLabel(AppLocalizations l10n, String kind) {
    return switch (kind) {
      'copyPassword' => l10n.copyPassword,
      'copyUsername' => l10n.copyUsername,
      'favorite' => l10n.favorite,
      'copyTotp' => l10n.copyCode,
      'trash' => l10n.moveToTrash,
      _ => l10n.swipeActionOff,
    };
  }

  Future<void> _pickSwipeAction(
    BuildContext context, {
    required bool right,
  }) async {
    final l10n = AppLocalizations.of(context);
    final current = right
        ? controller.settings.swipeRightAction
        : controller.settings.swipeLeftAction;
    final chosen = await kvShowModalBottomSheet<String>(
      context: context,
      backgroundColor: vaultPopupFill(context),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  right ? l10n.swipeRightAction : l10n.swipeLeftAction,
                ),
              ),
              for (final kind in SettingsStore.swipeActions)
                ListTile(
                  key: Key('swipe-choice-$kind'),
                  title: Text(_swipeActionLabel(l10n, kind)),
                  trailing: current == kind ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, kind),
                ),
            ],
          ),
        );
      },
    );
    if (chosen == null) {
      return;
    }
    if (right) {
      await controller.setSwipeRightAction(chosen);
    } else {
      await controller.setSwipeLeftAction(chosen);
    }
  }

  Widget _security(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    return ListView(
      padding: _pagePadding(context),
      children: [
        KvGroup(
          children: [
            ListTile(
              title: Text(l10n.changeMasterPassword),
              subtitle: Text(l10n.changeMasterPasswordHelp),
              trailing: Icon(_settingsForward(context)),
              onTap: () => _changePassword(context),
            ),
          ],
        ),
        EncryptionRecoverySection(controller: controller),
        KvSectionLabel(l10n.autoLock),
        KvGroup(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                l10n.autoLockHelp,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            for (final seconds in SettingsStore.timeouts)
              KvRadioRow(
                label: _timeoutLabel(l10n, seconds),
                selected: _knownTimeout(settings.autoLockSeconds) == seconds,
                onTap: () => controller.setAutoLock(seconds),
              ),
            SwitchListTile(
              title: Text(l10n.lockOnLeave),
              value: settings.lockOnLeave,
              onChanged: controller.setLockOnLeave,
            ),
          ],
        ),
        const SizedBox(height: 16),
        KvGroup(
          children: [
            SwitchListTile(
              title: Text(l10n.travelMode),
              subtitle: Text(l10n.travelModeHelp),
              value: settings.travelMode,
              onChanged: (value) => controller.setTravelModeEnabled(
                enabled: value,
                title: kAppName,
                reason: l10n.travelModeConfirm,
                cancel: l10n.cancel,
                askPassword: (error) => _askMasterPassword(context, error),
              ),
            ),
            SwitchListTile(
              title: Text(l10n.expiryReminders),
              subtitle: Text(l10n.expiryRemindersHelp),
              value: settings.expiryReminders,
              onChanged: (value) => controller.setExpiryReminders(
                enabled: value,
                title: l10n.notifyExpiryTitle,
                body: l10n.notifyExpiryBody,
              ),
            ),
            if (settings.expiryReminders)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.expiryLeadTime,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      segments: [
                        for (final days in SettingsStore.expiryLeadChoices)
                          ButtonSegment(
                            value: days,
                            label: Text(l10n.expiryLeadDays(days)),
                          ),
                      ],
                      selected: {settings.expiryLeadDays},
                      onSelectionChanged: (value) =>
                          controller.setExpiryLeadDays(value.first),
                    ),
                  ],
                ),
              ),
            SwitchListTile(
              title: Text(l10n.coverGlanceSetting),
              subtitle: Text(l10n.coverGlanceHelp),
              value: settings.coverTwoFactorGlance,
              onChanged: (value) {
                settings.coverTwoFactorGlance = value;
                settings.save();
                controller.refreshVisible();
              },
            ),
            SwitchListTile(
              title: Text(l10n.biometric),
              value: settings.biometricEnabled,
              onChanged: (value) => controller.setBiometric(
                enabled: value,
                title: kAppName,
                reason: l10n.biometricReason(kAppName),
                cancel: l10n.cancel,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            l10n.autoLockNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        KvSectionLabel(l10n.privacyHeading),
        KvGroup(
          children: [
            SwitchListTile(
              title: Text(l10n.hideSensitive),
              value: settings.hideSensitiveFields,
              onChanged: controller.setHideSensitiveFields,
            ),
          ],
        ),
        KvSectionLabel(
          l10n.clipboardHeading,
          trailing: KvHelpButton(
            key: const Key('setting-help-clipboard'),
            title: l10n.helpClipboardTitle,
            body: l10n.helpClipboardBody,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(l10n.clearClipboard),
        ),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<int>(
            segments: [
              for (final seconds in SettingsStore.clipboardTimeouts)
                ButtonSegment(
                  value: seconds,
                  label: Text(_clipboardLabel(l10n, seconds)),
                ),
            ],
            selected: {_knownClipboard(settings.clipboardClearSeconds)},
            onSelectionChanged: (value) =>
                controller.setClipboardClear(value.first),
          ),
        ),
        const KeystoreLine(),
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
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsAutofillPasskeys,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            KvHelpButton(
              key: const Key('setting-help-autofill'),
              title: l10n.helpAutofillTitle,
              body: l10n.helpAutofillBody,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          passkeyHost() == PasskeyHost.android
              ? l10n.autofillIntro
              : l10n.autofillHostOther,
        ),
        const SizedBox(height: 16),
        if (passkeyHost() == PasskeyHost.android) ...[
          KvGroup(
            children: [
              KvSettingsRow(title: '1  ${l10n.autofillStep1}'),
              KvSettingsRow(title: '2  ${l10n.autofillStep2}'),
              KvSettingsRow(title: '3  ${l10n.autofillStep3}'),
            ],
          ),
          const SizedBox(height: 12),
        ],
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.lock_outline,
              title: l10n.autofillTrustFill,
            ),
            KvSettingsRow(icon: Icons.link, title: l10n.autofillTrustMatch),
            KvSettingsRow(
              icon: Icons.shield_outlined,
              title: l10n.autofillTrustLocal,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (passkeyHost() == PasskeyHost.android) ...[
          const AutofillServiceRow(),
          const SizedBox(height: 12),
        ],
        const PasskeySettingsCard(),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('setting-auto-copy-totp'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.autoCopyTotp)),
              KvHelpButton(
                key: const Key('setting-help-auto-copy-totp'),
                title: l10n.autoCopyTotp,
                body: l10n.autoCopyTotpHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.autoCopyTotpHelp),
          value: controller.settings.autoCopyTotp,
          onChanged: controller.setAutoCopyTotp,
        ),
        SwitchListTile(
          key: const Key('setting-autofill-inline'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.autofillInline)),
              KvHelpButton(
                key: const Key('setting-help-autofill-inline'),
                title: l10n.autofillInline,
                body: l10n.autofillInlineHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.autofillInlineHelp),
          value: controller.settings.autofillInline,
          onChanged: controller.setAutofillInline,
        ),
        SwitchListTile(
          key: const Key('setting-autofill-cards'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.autofillCards)),
              KvHelpButton(
                key: const Key('setting-help-autofill-cards'),
                title: l10n.autofillCards,
                body: l10n.autofillCardsHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.autofillCardsHelp),
          value: controller.settings.autofillCards,
          onChanged: controller.setAutofillCards,
        ),
        SwitchListTile(
          key: const Key('setting-autofill-identity'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.autofillIdentity)),
              KvHelpButton(
                key: const Key('setting-help-autofill-identity'),
                title: l10n.autofillIdentity,
                body: l10n.autofillIdentityHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.autofillIdentityHelp),
          value: controller.settings.autofillIdentity,
          onChanged: controller.setAutofillIdentity,
        ),
        SwitchListTile(
          key: const Key('setting-autofill-save'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.autofillSavePrompt)),
              KvHelpButton(
                key: const Key('setting-help-autofill-save'),
                title: l10n.autofillSavePrompt,
                body: l10n.autofillSavePromptHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.autofillSavePromptHelp),
          value: controller.settings.autofillSave,
          onChanged: controller.setAutofillSave,
        ),
        SwitchListTile(
          key: const Key('setting-autofill-totp'),
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.fillTotpAutomatically)),
              KvHelpButton(
                key: const Key('setting-help-autofill-totp'),
                title: l10n.fillTotpAutomatically,
                body: l10n.fillTotpAutomaticallyHelpBody,
              ),
            ],
          ),
          subtitle: Text(l10n.fillTotpAutomaticallyHelp),
          value: controller.settings.autofillFillTotp,
          onChanged: controller.setAutofillFillTotp,
        ),
      ],
    );
  }

  Widget _desktop(BuildContext context, AppLocalizations l10n) {
    final settings = controller.settings;
    return ListView(
      padding: _pagePadding(context),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            key: const Key('setting-help-desktop'),
            title: l10n.desktopSettingsHelpTitle,
            body: l10n.desktopSettingsHelpBody,
          ),
        ),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.timer_outlined,
              title: l10n.autoLock,
              subtitle: l10n.desktopAutoLockHelp,
            ),
            KvSettingsRow(
              icon: Icons.content_paste_off_outlined,
              title: l10n.clearClipboard,
              subtitle: l10n.desktopClipboardHelp,
            ),
            SwitchListTile(
              key: const Key('setting-close-to-tray'),
              title: Text(l10n.desktopCloseToTray),
              subtitle: Text(l10n.desktopCloseToTrayHelp),
              value: settings.closeToTray,
              onChanged: controller.setCloseToTray,
            ),
          ],
        ),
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
          title: Text(l10n.checkCompromised),
          subtitle: Text(l10n.checkCompromisedHelp),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              KvHelpButton(
                key: const Key('setting-help-breach'),
                title: l10n.helpBreachCheckTitle,
                body: l10n.helpBreachCheckBody,
              ),
              Icon(_settingsForward(context)),
            ],
          ),
          onTap: () => _checkBreaches(context),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.allowScreenshots)),
              KvHelpButton(
                key: const Key('setting-help-screenshots'),
                title: l10n.helpScreenshotsTitle,
                body: l10n.helpScreenshotsBody,
              ),
            ],
          ),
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
          key: const Key('audit-age-dropdown'),
          initialValue: chosen,
          isExpanded: true,
          dropdownColor: Theme.of(context).canvasColor,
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
        Center(
          child: Text(
            kAppName,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 8),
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

  Future<String?> _askMasterPassword(BuildContext context, String? errorToken) {
    final l10n = AppLocalizations.of(context);
    final password = TextEditingController();
    return kvShowDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.travelModeConfirm),
          content: TextField(
            controller: password,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: InputDecoration(
              labelText: l10n.masterPassword,
              errorText: errorToken == null
                  ? null
                  : explainToken(
                      l10n,
                      errorToken,
                      controller.core.minMasterLength,
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, password.text),
              child: Text(l10n.unlockButton),
            ),
          ],
        );
      },
    ).whenComplete(password.dispose);
  }

  Future<void> _changePassword(BuildContext context) {
    return kvShowDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ChangePasswordDialog(controller: controller),
    );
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
    await kvShowDialog<void>(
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

  Future<void> _erase(BuildContext context) {
    return kvShowDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _EraseVaultDialog(controller: controller),
    );
  }

  Future<void> _note(BuildContext context, String title, String body) async {
    final l10n = AppLocalizations.of(context);
    await kvShowDialog<void>(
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
    await controller.runWithAutoLockSuppressed(
      () => FilePicker.saveFile(
        dialogTitle: l10n.exportBackup,
        fileName: 'keyvault-backup.keyvault',
        bytes: bytes,
      ),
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

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.controller});

  final VaultController controller;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GlassDialog(
      title: Text(l10n.changeMasterPassword),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _secretField(_current, l10n.currentMasterPassword),
            _secretField(_next, l10n.newMasterPassword),
            _secretField(_confirm, l10n.confirmPassword),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  _error!,
                  key: const Key('change-password-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 12),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? l10n.working : l10n.save),
        ),
      ],
    );
  }

  Widget _secretField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      enabled: !_busy,
      obscureText: true,
      enableIMEPersonalizedLearning: false,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      decoration: InputDecoration(labelText: label),
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final current = _current.text;
    final password = _next.text;
    final confirm = _confirm.text;
    if (current.isEmpty || password.isEmpty || confirm.isEmpty) {
      setState(() => _error = l10n.passwordRequired);
      return;
    }
    if (password != confirm) {
      setState(() => _error = l10n.passwordsDoNotMatch);
      return;
    }
    final feedback = passwordFeedback(
      l10n,
      password,
      widget.controller.strength(password),
    );
    if (password.characters.length < widget.controller.core.minMasterLength ||
        repeatedPassword(password) ||
        widget.controller.strength(password) < 3) {
      setState(() => _error = feedback ?? l10n.passwordWeakScore);
      return;
    }
    final choice = await offerBreachCheck(context);
    if (!mounted || choice == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (choice) {
      try {
        final count = await widget.controller.core.breachCount(password);
        if (count > 0) {
          if (mounted) {
            setState(() {
              _busy = false;
              _error = l10n.breachedPassword;
            });
          }
          return;
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = l10n.breachUnavailable;
          });
        }
        return;
      }
    }
    final ok = await widget.controller.changeMasterPassword(
      current: current,
      password: password,
      confirm: confirm,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      _error = explainToken(
        l10n,
        widget.controller.errorToken,
        widget.controller.core.minMasterLength,
      );
    });
  }
}

class _EraseVaultDialog extends StatefulWidget {
  const _EraseVaultDialog({required this.controller});

  final VaultController controller;

  @override
  State<_EraseVaultDialog> createState() => _EraseVaultDialogState();
}

class _EraseVaultDialogState extends State<_EraseVaultDialog> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GlassDialog(
      title: Text(l10n.eraseConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.eraseConfirmBody),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: InputDecoration(labelText: l10n.erasePassword),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              key: const Key('erase-vault-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy ? l10n.working : l10n.eraseAction,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_password.text.isEmpty) {
      setState(() => _error = l10n.passwordRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.controller.eraseEverything(_password.text);
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      _error = explainToken(
        l10n,
        widget.controller.errorToken,
        widget.controller.core.minMasterLength,
      );
    });
  }
}

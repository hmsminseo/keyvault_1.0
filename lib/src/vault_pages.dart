import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/generator_controls.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/backup_pages.dart';
import 'package:keyvault/src/import_pages.dart';
import 'package:keyvault/src/item_extras.dart';
import 'package:keyvault/src/passkey_pages.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_sheet.dart';
import 'package:keyvault/src/kv_shader.dart';
import 'package:keyvault/src/kv_swipe.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/cover_screen.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/list_index.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/security_pages.dart';
import 'package:keyvault/src/settings_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/tile_grid.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_features.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:keyvault/src/website_icon.dart';
import 'package:material_ui/material_ui.dart';

enum VaultSlot { compact, primary, secondary }

/// Clears the floating bar, the system gesture area, and the keyboard so the
/// last field and the Save button can scroll into view.
EdgeInsetsGeometry barClearance(
  BuildContext context,
  EdgeInsetsGeometry padding,
) {
  final media = MediaQuery.of(context);
  return padding.add(
    EdgeInsets.only(bottom: media.padding.bottom + media.viewInsets.bottom),
  );
}

String vaultTitle(AppLocalizations l10n, VaultController controller) {
  if (controller.emergencyKitOpen) {
    return l10n.emergencyKitTitle;
  }
  if (controller.recoveryScreen) {
    return l10n.emergencyRecoveryKey;
  }
  if (controller.adding) {
    if (controller.draftCategory == null) {
      return l10n.chooseCategory;
    }
    if (controller.editing) {
      return l10n.editItem;
    }
    return controller.draftCategory == 'login' ? l10n.addLogin : l10n.addItem;
  }
  if (controller.openPasskeyId != null) {
    final passkey = controller.openPasskeyView();
    if (passkey != null && passkey.rpName.isNotEmpty) {
      return passkey.rpName;
    }
    return l10n.categoryPasskey;
  }
  if (controller.openItemId != null) {
    final match = controller.items.where(
      (row) => row.id == controller.openItemId,
    );
    if (match.isNotEmpty && match.first.title.isNotEmpty) {
      return match.first.title;
    }
    return l10n.details;
  }
  if (controller.showingGenerator) {
    return l10n.passwordGenerator;
  }
  if (controller.showingTrash) {
    return l10n.recentlyDeleted;
  }
  if (controller.showingDuplicates) {
    return l10n.duplicatesTitle;
  }
  if (controller.showingConflicts) {
    return l10n.conflictReviewTitle;
  }
  if (controller.auditKind != null) {
    return auditLabel(l10n, controller.auditKind!);
  }
  if (controller.settingsPage == SettingsPage.sharing) {
    return sharingScreenTitle(l10n, controller.sharingPane);
  }
  if (controller.settingsPage != null) {
    return settingsLabel(l10n, controller);
  }
  if (controller.categoryFilter != null) {
    return categoryLabel(l10n, controller.categoryFilter!);
  }
  if (controller.tagFilter != null) {
    return controller.tagFilter!;
  }
  if (controller.favoritesOnlyFilter) {
    return l10n.favorites;
  }
  return switch (controller.section) {
    VaultSection.items => l10n.allItems,
    VaultSection.browse => l10n.browse,
    VaultSection.audit => l10n.audit,
    VaultSection.settings => l10n.settings,
  };
}

String categoryLabel(AppLocalizations l10n, String category) {
  return switch (category) {
    'login' => l10n.categoryLogin,
    'card' => l10n.categoryCard,
    'identity' => l10n.categoryIdentity,
    'note' => l10n.categoryNote,
    'password' => l10n.categoryPassword,
    'passkey' => l10n.categoryPasskey,
    'ssh' => l10n.categorySsh,
    'api' => l10n.categoryApi,
    'wifi' => l10n.categoryWifi,
    _ => l10n.categoryMore,
  };
}

String fieldLabel(AppLocalizations l10n, String key) {
  return switch (key) {
    'title' => l10n.fieldTitle,
    'username' => l10n.username,
    'password' => l10n.password,
    'url' => l10n.url,
    'notes' => l10n.notes,
    'totp' => l10n.totpSecret,
    'holder' => l10n.cardHolder,
    'number' => l10n.cardNumber,
    'expiry' => l10n.cardExpiry,
    'cvv' => l10n.cardCvv,
    'body' => l10n.noteBody,
    'first_name' => l10n.firstName,
    'last_name' => l10n.lastName,
    'email' => l10n.email,
    'phone' => l10n.phone,
    'address' => l10n.address,
    'id_number' => l10n.idNumber,
    'history' => l10n.autofillHistory,
    'comment' => l10n.sshComment,
    'public_key' => l10n.sshPublicKey,
    'private_key' => l10n.sshPrivateKey,
    'fingerprint' => l10n.sshFingerprint,
    'provider' => l10n.apiProvider,
    'token' => l10n.apiToken,
    'scopes' => l10n.apiScopes,
    'environment' => l10n.apiEnvironment,
    'ssid' => l10n.wifiSsid,
    'security' => l10n.wifiSecurity,
    'hidden' => l10n.wifiHidden,
    _ => key,
  };
}

String auditLabel(AppLocalizations l10n, String kind) {
  return switch (kind) {
    'weak' => l10n.auditWeak,
    'identical' => l10n.auditReused,
    'old' => l10n.auditOld,
    'compromised' => l10n.auditCompromised,
    'breached' => l10n.auditBreached,
    'totp' => l10n.auditTotp,
    'excluded' => l10n.auditExcluded,
    _ => l10n.passwordGenerator,
  };
}

String settingsLabel(AppLocalizations l10n, VaultController controller) {
  return switch (controller.settingsPage) {
    SettingsPage.general => l10n.appearance,
    SettingsPage.security => l10n.settingsSecurity,
    SettingsPage.autofill => l10n.settingsAutofill,
    SettingsPage.sync => l10n.settingsSync,
    SettingsPage.advanced => l10n.settingsAdvanced,
    SettingsPage.about => l10n.settingsAbout,
    SettingsPage.sharing => l10n.sharingMineTitle,
    SettingsPage.desktop => l10n.desktopSettingsTitle,
    SettingsPage.browserExtension => l10n.browserExtensionTitle,
    SettingsPage.vaults => l10n.vaultSwitcher,
    SettingsPage.importPasswords => switch (controller.importPane) {
      ImportPane.sources => l10n.importSourceTitle,
      ImportPane.unlock => l10n.importUnlockTitle,
      ImportPane.preview => l10n.importPreviewTitle,
      ImportPane.done => l10n.importDoneTitle,
    },
    SettingsPage.backupKit => l10n.backupKitTitle,
    null => l10n.settings,
  };
}

String sharingScreenTitle(AppLocalizations l10n, SharingPane pane) {
  return switch (pane) {
    SharingPane.mine => l10n.sharingMineTitle,
    SharingPane.add => l10n.sharingAddContact,
    SharingPane.share => l10n.sharingShareItem,
    SharingPane.import => l10n.sharingImportItem,
  };
}

IconData categoryIcon(String category) {
  return switch (category) {
    'login' => Icons.key,
    'card' => Icons.credit_card,
    'identity' => Icons.badge_outlined,
    'note' => Icons.sticky_note_2_outlined,
    'password' => Icons.password,
    'passkey' => Icons.key_outlined,
    'ssh' => Icons.terminal,
    'api' => Icons.vpn_key_outlined,
    'wifi' => Icons.wifi,
    _ => Icons.more_horiz,
  };
}

Color categoryColor(String category) => badgeColor(category);

class VaultBody extends StatelessWidget {
  const VaultBody({
    super.key,
    required this.controller,
    required this.slot,
    required this.desktop,
    this.hideSearch = false,
    this.hostBulkBar = false,
  });

  final VaultController controller;
  final VaultSlot slot;
  final bool desktop;
  final bool hideSearch;
  final bool hostBulkBar;

  @override
  Widget build(BuildContext context) {
    if (slot == VaultSlot.secondary) {
      final pane = _secondaryPane();
      if (!controller.canBack ||
          (controller.openItemId != null && !controller.adding)) {
        return pane;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              tooltip: AppLocalizations.of(context).back,
              onPressed: controller.handleBack,
              icon: const Icon(Icons.arrow_back),
            ),
          ),
          Expanded(child: pane),
        ],
      );
    }
    final preferList =
        slot == VaultSlot.primary &&
        !controller.adding &&
        (controller.openItemId != null ||
            controller.openPasskeyId != null ||
            controller.showingGenerator ||
            controller.auditKind != null ||
            controller.showingTrash ||
            controller.showingDuplicates ||
            controller.showingConflicts ||
            controller.settingsPage != null);
    return _stack(preferList: preferList);
  }

  Widget _secondaryPane() {
    if (controller.openPasskeyId != null && !controller.adding) {
      return PasskeyDetailPage(controller: controller);
    }
    if (controller.openItemId != null && !controller.adding) {
      return ItemDetailPage(controller: controller);
    }
    if (controller.showingGenerator) {
      return GeneratorPage(controller: controller);
    }
    if (controller.showingTrash) {
      return RecentlyDeletedPage(controller: controller);
    }
    if (controller.showingDuplicates) {
      return DuplicateFinderPage(controller: controller);
    }
    if (controller.showingConflicts) {
      return ConflictReviewPage(controller: controller);
    }
    if (controller.auditKind != null) {
      if (onlineAudits.contains(controller.auditKind)) {
        return _OnlineLater(kind: controller.auditKind!);
      }
      return ItemListPage(controller: controller, audit: true, showSort: false);
    }
    if (controller.settingsPage == SettingsPage.importPasswords) {
      return ImportPage(controller: controller);
    }
    if (controller.settingsPage == SettingsPage.backupKit) {
      return BackupKitPage(controller: controller);
    }
    if (controller.emergencyKitOpen) {
      return EmergencyKitPage(controller: controller);
    }
    if (controller.recoveryScreen) {
      return RecoveryKeyScreen(controller: controller);
    }
    if (controller.settingsPage != null) {
      return SettingsPageBody(controller: controller);
    }
    return _Hint(controller: controller);
  }

  Widget _stack({required bool preferList}) {
    if (controller.adding && !preferList) {
      if (controller.draftCategory == null) {
        return CategoryPicker(controller: controller);
      }
      return ItemForm(
        controller: controller,
        category: controller.draftCategory!,
      );
    }
    if (controller.openPasskeyId != null && !preferList) {
      return PasskeyDetailPage(controller: controller);
    }
    if (controller.openItemId != null && !preferList) {
      return ItemDetailPage(
        controller: controller,
        heroTag: slot == VaultSlot.compact ? controller.openItemHeroTag : null,
      );
    }
    if (controller.showingGenerator && !preferList) {
      return GeneratorPage(controller: controller);
    }
    if (controller.showingTrash && !preferList) {
      return RecentlyDeletedPage(controller: controller);
    }
    if (controller.showingDuplicates && !preferList) {
      return DuplicateFinderPage(controller: controller);
    }
    if (controller.showingConflicts && !preferList) {
      return ConflictReviewPage(controller: controller);
    }
    if (controller.auditKind != null && !preferList) {
      if (onlineAudits.contains(controller.auditKind)) {
        return _OnlineLater(kind: controller.auditKind!);
      }
      return ItemListPage(controller: controller, audit: true, showSort: false);
    }
    if (controller.settingsPage == SettingsPage.importPasswords &&
        !preferList) {
      return ImportPage(controller: controller);
    }
    if (controller.settingsPage == SettingsPage.backupKit && !preferList) {
      return BackupKitPage(controller: controller);
    }
    if (controller.emergencyKitOpen && !preferList) {
      return EmergencyKitPage(controller: controller);
    }
    if (controller.recoveryScreen && !preferList) {
      return RecoveryKeyScreen(controller: controller);
    }
    if (controller.settingsPage != null && !preferList) {
      return SettingsPageBody(controller: controller);
    }
    if ((controller.categoryFilter != null ||
            controller.tagFilter != null ||
            controller.favoritesOnlyFilter) &&
        !preferList) {
      return ItemListPage(
        controller: controller,
        audit: false,
        showSort: true,
        hideSearch: hideSearch,
        hostBulkBar: hostBulkBar,
      );
    }
    if (preferList) {
      if (controller.auditKind != null &&
          countedAudits.contains(controller.auditKind)) {
        return ItemListPage(
          controller: controller,
          audit: true,
          showSort: false,
        );
      }
      return switch (controller.section) {
        VaultSection.items => ItemListPage(
          controller: controller,
          audit: false,
          showSort: true,
          hideSearch: hideSearch,
          hostBulkBar: hostBulkBar,
        ),
        VaultSection.browse => BrowsePage(controller: controller),
        VaultSection.audit => AuditPage(controller: controller),
        VaultSection.settings => SettingsMenu(controller: controller),
      };
    }
    return switch (controller.section) {
      VaultSection.items => ItemListPage(
        controller: controller,
        audit: false,
        showSort: true,
        hideSearch: hideSearch,
        hostBulkBar: hostBulkBar,
      ),
      VaultSection.browse => BrowsePage(controller: controller),
      VaultSection.audit => AuditPage(controller: controller),
      VaultSection.settings => SettingsMenu(controller: controller),
    };
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = switch (controller.section) {
      VaultSection.items => l10n.selectItem,
      VaultSection.browse => l10n.chooseCategory,
      VaultSection.audit => l10n.audit,
      VaultSection.settings => l10n.chooseSetting,
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}

class _OnlineLater extends StatelessWidget {
  const _OnlineLater({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: barClearance(context, const EdgeInsets.all(24)),
      children: [
        Text(
          auditLabel(l10n, kind),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(l10n.checkOnlineSoon),
      ],
    );
  }
}

class ItemSearchField extends StatelessWidget {
  const ItemSearchField({
    super.key,
    required this.controller,
    this.showSort = false,
    this.hint,
  });

  final VaultController controller;
  final bool showSort;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 8),
      child: GlassPanel(
        blur: true,
        radius: 24,
        child: SizedBox(
          height: 48,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Icon(Icons.search, color: scheme.onSurfaceVariant),
              ),
              Expanded(
                child: TextField(
                  key: const Key('item-search-field'),
                  focusNode: controller.searchFocus,
                  textAlignVertical: TextAlignVertical.center,
                  style: textStyle,
                  decoration: InputDecoration(
                    hintText: hint ?? l10n.searchLabel,
                    hintStyle: textStyle?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    isDense: true,
                    isCollapsed: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                  onChanged: controller.setQuery,
                ),
              ),
              if (showSort)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: PopupMenuButton<String>(
                    key: const Key('item-sort-menu'),
                    tooltip: l10n.sort,
                    padding: EdgeInsets.zero,
                    color: Theme.of(context).popupMenuTheme.color,
                    surfaceTintColor: Colors.transparent,
                    onSelected: (value) {
                      if (value == 'favorites') {
                        controller.toggleFavoritesFirst();
                      } else {
                        controller.setSort(recent: value == 'recent');
                      }
                    },
                    itemBuilder: (context) => [
                      CheckedPopupMenuItem(
                        value: 'title',
                        checked: !controller.sortRecent,
                        child: Text(l10n.sortTitle),
                      ),
                      CheckedPopupMenuItem(
                        value: 'recent',
                        checked: controller.sortRecent,
                        child: Text(l10n.sortRecent),
                      ),
                      CheckedPopupMenuItem(
                        value: 'favorites',
                        checked: controller.favoritesFirst,
                        child: Text(l10n.favoritesFirst),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class ItemListPage extends StatelessWidget {
  const ItemListPage({
    super.key,
    required this.controller,
    required this.audit,
    required this.showSort,
    this.hideSearch = false,
    this.hostBulkBar = false,
  });

  final VaultController controller;
  final bool audit;
  final bool showSort;
  final bool hideSearch;
  final bool hostBulkBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.visibleItems(auditList: audit);
    final letters = !controller.sortRecent;
    final dense =
        MediaQuery.sizeOf(context).width >= 430 &&
        MediaQuery.sizeOf(context).width < 600;
    final groups = _groups(rows, letters, !audit, l10n.favorites);
    final chips = [
      (null, '${l10n.filterAll} ${controller.items.length}'),
      ('login', '${l10n.logins} ${controller.countCategory('login')}'),
      ('card', '${l10n.categoryCard} ${controller.countCategory('card')}'),
      (
        'identity',
        '${l10n.categoryIdentity} ${controller.countCategory('identity')}',
      ),
      ('note', '${l10n.categoryNote} ${controller.countCategory('note')}'),
      ('passkey', '${l10n.passkeys} ${controller.passkeys.length}'),
      ('ssh', '${l10n.categorySsh} ${controller.countCategory('ssh')}'),
      ('api', '${l10n.categoryApi} ${controller.countCategory('api')}'),
    ];
    return Stack(
      children: [
        Column(
          children: [
            if (!audit && controller.settings.travelMode)
              const TravelModeBanner(),
            if (!hideSearch && !audit)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: ItemSearchField(
                        controller: controller,
                        showSort: showSort,
                        hint: l10n.searchItems(controller.items.length),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.lockAction,
                      onPressed: controller.lock,
                      icon: const Icon(Icons.lock_outline),
                    ),
                  ],
                ),
              )
            else if (!hideSearch)
              ItemSearchField(controller: controller, showSort: showSort),
            if (!audit)
              KvGlidingChipRow(
                selectedId: controller.chipCategory ?? 'all',
                children: [
                  for (final chip in chips)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: KvPressScale(
                        child: KvChipAnchor(
                          id: chip.$1 ?? 'all',
                          child: FilterChip(
                            label: Text(chip.$2),
                            selected: controller.chipCategory == chip.$1,
                            selectedColor: Colors.transparent,
                            onSelected: (_) {
                              controller.chipCategory = chip.$1;
                              if (chip.$1 == 'passkey') {
                                controller.enforceSecureScreen();
                              } else {
                                controller.restoreSecureScreen();
                              }
                              controller.refreshVisible();
                            },
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            if (!audit) SmartFilterBar(controller: controller),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is OverscrollNotification &&
                      notification.overscroll < 0 &&
                      notification.metrics.pixels <= 0) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    final field = FocusScope.of(context).focusedChild;
                    if (field == null) {
                      FocusScope.of(context).nextFocus();
                    }
                  }
                  return false;
                },
                child: AnimatedSwitcher(
                  duration: kvReduceMotion(context)
                      ? KvMotion.reducedFade
                      : KvMotion.tabSwitch,
                  switchInCurve: KvMotion.easeOutStrong,
                  switchOutCurve: KvMotion.easeOutSnappy,
                  transitionBuilder: (child, animation) {
                    return kvFadeSlidePx(
                      animation: animation,
                      begin: const Offset(0, KvMotion.tabSlidePx),
                      reduceMotion: kvReduceMotion(context),
                      child: child,
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(
                      '${controller.chipCategory}-${controller.smartFilter}-'
                      '${controller.showingPasskeys}-$audit',
                    ),
                    child: !audit && controller.showingPasskeys
                        ? PasskeyListPage(controller: controller)
                        : rows.isEmpty
                        ? _EmptyVault(controller: controller, audit: audit)
                        : ListView.builder(
                            controller: audit ? null : controller.listScroll,
                            padding: EdgeInsetsDirectional.fromSTEB(
                              16,
                              8,
                              16,
                              (hideSearch
                                      ? 24
                                      : controller.selecting
                                      ? 32
                                      : 24) +
                                  MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: groups.length,
                            itemBuilder: (context, index) {
                              final group = groups[index];
                              var start = 0;
                              for (var g = 0; g < index; g++) {
                                start += groups[g].rows.length;
                              }
                              return _SectionCard(
                                header: group.header,
                                dense: dense,
                                children: [
                                  for (
                                    var i = 0;
                                    i < group.rows.length;
                                    i++
                                  ) ...[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant,
                                      ),
                                    KvListEntrance(
                                      key: ValueKey(
                                        'enter-${controller.listEntranceEpoch}-'
                                        '${group.rows[i].id}',
                                      ),
                                      index: start + i,
                                      epoch: controller.listEntranceEpoch,
                                      child: _ItemRow(
                                        key: ValueKey(group.rows[i].id),
                                        controller: controller,
                                        item: group.rows[i],
                                        dense: dense,
                                        heroTag: kvItemHeroTag(
                                          group.rows[i].id,
                                          favoriteSection:
                                              group.header == l10n.favorites,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!audit && !hostBulkBar)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: BulkActionBar(controller: controller),
          ),
      ],
    );
  }
}

class _EmptyVault extends StatelessWidget {
  const _EmptyVault({required this.controller, required this.audit});

  final VaultController controller;
  final bool audit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (audit || controller.query.isNotEmpty) {
      return Center(
        child: Text(controller.query.isEmpty ? l10n.noItems : l10n.noMatches),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const KvEmptyFloat(child: Icon(Icons.lock_open_rounded, size: 40)),
        const SizedBox(height: 12),
        Text(
          l10n.emptyVaultTitle,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(l10n.emptyVaultBody),
        const SizedBox(height: 16),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.add,
              title: l10n.addItem,
              subtitle: l10n.addItemHelp,
              onTap: () {
                kvShowModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => AddItemSheet(controller: controller),
                );
              },
            ),
            KvSettingsRow(
              icon: Icons.file_open_outlined,
              title: l10n.importBackup,
              subtitle: l10n.importBackupHelp,
              onTap: () {},
            ),
          ],
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.controller,
    required this.item,
    this.dense = false,
    this.heroTag,
  });

  final VaultController controller;
  final ItemSummary item;
  final bool dense;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final selected = controller.openItemId == item.id;
    final l10n = AppLocalizations.of(context);
    final weak = controller.weakIds.contains(item.id);
    final reused = controller.reusedIds.contains(item.id);
    final health = weak
        ? l10n.weakPassword
        : reused
        ? l10n.reusedPassword
        : null;
    return KvRubberSwipe(
      key: ValueKey('swipe-${item.id}'),
      enabled: !controller.selecting,
      startAction: _swipeAction(
        context,
        controller,
        item,
        controller.settings.swipeRightAction,
      ),
      endAction: _swipeAction(
        context,
        controller,
        item,
        controller.settings.swipeLeftAction,
      ),
      child: KvRowPress(
        child: AnimatedScale(
          scale:
              controller.selecting &&
                  controller.selectedIds.contains(item.id) &&
                  !kvReduceMotion(context)
              ? 0.985
              : 1,
          duration: kvReduceMotion(context) ? Duration.zero : KvMotion.checkbox,
          curve: KvMotion.easeOutStrong,
          child: Material(
            color: selected
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            child: InkWell(
              onTap: () {
                if (controller.selecting) {
                  controller.toggleSelected(item.id);
                } else {
                  controller.openItem(item.id, heroTag: heroTag);
                }
              },
              onLongPress: () => controller.beginSelecting(item.id),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: dense ? 8 : 12,
                ),
                child: Row(
                  children: [
                    _SelectCheck(controller: controller, itemId: item.id),
                    HeroMode(
                      enabled: controller.openItemId == null,
                      child: Hero(
                        tag:
                            heroTag ??
                            kvItemHeroTag(item.id, favoriteSection: false),
                        child: ItemBadge(
                          title: item.title,
                          category: item.category,
                          url: item.url,
                          customIcon: item.customIcon,
                          enabled: controller.settings.websiteIcons,
                          epoch: controller.iconEpoch,
                          load: controller.icons.load,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (health != null)
                            Text(
                              item.subtitle.isEmpty
                                  ? health
                                  : '$health · ${item.subtitle}',
                              style: TextStyle(
                                color: weak
                                    ? Theme.of(context).colorScheme.error
                                    : KvStatus.of(context).warning,
                              ),
                            )
                          else if (controller.settings.showSubtitles &&
                              item.subtitle.isNotEmpty)
                            Text(
                              item.subtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    if (item.favorite)
                      KvFavoriteStar(
                        favorite: true,
                        color: KvStatus.of(context).warning,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

KvSwipeAction _swipeAction(
  BuildContext context,
  VaultController controller,
  ItemSummary item,
  String kind,
) {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  Future<void> Function()? trigger;
  var label = l10n.swipeActionOff;
  var icon = Icons.block;
  var color = scheme.onSurfaceVariant;
  switch (kind) {
    case 'copyPassword':
      final secret = controller.readSecret(item.id, 'password') ?? '';
      label = l10n.copyPassword;
      icon = Icons.password;
      color = scheme.primary;
      if (secret.isNotEmpty) {
        trigger = () =>
            controller.copy(secret, kind: CopyKind.password, itemId: item.id);
      }
    case 'copyUsername':
      final username = controller.readSecret(item.id, 'username') ?? '';
      label = l10n.copyUsername;
      icon = Icons.person_outline;
      color = scheme.primary;
      if (username.isNotEmpty) {
        trigger = () => controller.copy(username, kind: CopyKind.username);
      }
    case 'favorite':
      label = l10n.favorite;
      icon = item.favorite ? Icons.star : Icons.star_outline;
      color = KvStatus.of(context).warning;
      trigger = () => controller.toggleFavoriteId(item.id);
    case 'copyTotp':
      final secret = controller.readSecret(item.id, 'totp') ?? '';
      label = l10n.copyCode;
      icon = Icons.pin_outlined;
      color = scheme.primary;
      if (secret.isNotEmpty) {
        trigger = () =>
            controller.copy(controller.totp(secret).code, kind: CopyKind.otp);
      }
    case 'trash':
      label = l10n.moveToTrash;
      icon = Icons.delete_outline;
      color = scheme.error;
      trigger = () => controller.deleteItemById(item.id);
    default:
      break;
  }
  return KvSwipeAction(
    label: label,
    icon: icon,
    color: color,
    onTrigger: trigger,
  );
}

class _SelectCheck extends StatelessWidget {
  const _SelectCheck({required this.controller, required this.itemId});

  final VaultController controller;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? KvMotion.reducedFade : KvMotion.checkbox,
      switchInCurve: KvMotion.easeOutStrong,
      switchOutCurve: KvMotion.easeOutStrong,
      transitionBuilder: (child, animation) {
        final fade = FadeTransition(opacity: animation, child: child);
        if (reduce) {
          return fade;
        }
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(
              begin: KvMotion.selectEnterScale,
              end: 1,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: controller.selecting
          ? Checkbox(
              key: Key('item-checkbox-$itemId'),
              value: controller.selectedIds.contains(itemId),
              onChanged: (_) => controller.toggleSelected(itemId),
            )
          : const SizedBox.shrink(key: ValueKey('item-checkbox-off')),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.header,
    required this.children,
    this.dense = false,
  });

  final String header;
  final List<Widget> children;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 10 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 4, 8),
              child: Text(
                header,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          VaultCard(child: Column(children: children)),
        ],
      ),
    );
  }
}

class BrowsePage extends StatelessWidget {
  const BrowsePage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final needle = controller.query.trim().toLowerCase();
    final categories =
        [
              'login',
              'card',
              'identity',
              'note',
              'password',
              'wifi',
              'passkey',
              'more',
            ]
            .where(
              (id) => categoryLabel(l10n, id).toLowerCase().contains(needle),
            )
            .toList();
    final tags = controller.tagCounts().where((row) {
      return needle.isEmpty || row.tag.toLowerCase().contains(needle);
    }).toList();
    final favoriteCount = controller.items.where((row) => row.favorite).length;
    return Column(
      children: [
        ItemSearchField(controller: controller),
        Expanded(
          child: ListView(
            padding: barClearance(
              context,
              const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
            ),
            children: [
              KvSectionLabel(l10n.categories),
              IconTileGrid(
                children: [
                  IconTile(
                    icon: Icons.list_alt,
                    color: KvColors.badgeOther,
                    label: l10n.allItems,
                    count: controller.settings.showItemCounts
                        ? controller.items.length
                        : null,
                    onTap: () => controller.showSection(VaultSection.items),
                  ),
                  for (final id in categories)
                    IconTile(
                      icon: categoryIcon(id),
                      color: categoryColor(id),
                      label: categoryLabel(l10n, id),
                      count: controller.settings.showItemCounts
                          ? (id == 'passkey'
                                ? controller.passkeys.length
                                : controller.countCategory(id))
                          : null,
                      onTap: () => controller.openCategory(id),
                    ),
                  IconTile(
                    icon: Icons.star_outline,
                    color: KvStatus.of(context).warning,
                    label: l10n.favorites,
                    count: controller.settings.showItemCounts
                        ? favoriteCount
                        : null,
                    onTap: controller.openFavorites,
                  ),
                  IconTile(
                    icon: Icons.delete_outline,
                    color: KvColors.badgeOther,
                    label: l10n.recentlyDeleted,
                    count: controller.settings.showItemCounts
                        ? controller.trashItems.length
                        : null,
                    onTap: controller.openTrash,
                  ),
                ],
              ),
              KvSectionLabel(l10n.tags),
              GlassPanel(
                blur: false,
                radius: 18,
                child: Column(
                  children: [
                    if (tags.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(l10n.noItems),
                        ),
                      )
                    else
                      for (var i = 0; i < tags.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        InkWell(
                          onTap: () => controller.openTag(tags[i].tag),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                const _IconBadge(
                                  icon: Icons.label_outline,
                                  color: Color(0xFF8B909A),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(tags[i].tag)),
                                if (controller.settings.showItemCounts)
                                  _CountChevron(count: tags[i].count)
                                else
                                  Icon(_forward(context)),
                              ],
                            ),
                          ),
                        ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

IconData _forward(BuildContext context) {
  return Directionality.of(context) == TextDirection.rtl
      ? Icons.chevron_left
      : Icons.chevron_right;
}

class _CountChevron extends StatelessWidget {
  const _CountChevron({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [Text('$count'), Icon(_forward(context))],
    );
  }
}

class AuditPage extends StatefulWidget {
  const AuditPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  bool _fixNextOpen = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final l10n = AppLocalizations.of(context);
    final counts = controller.audit;
    final needle = controller.query.trim().toLowerCase();
    bool show(String title) =>
        needle.isEmpty || title.toLowerCase().contains(needle);
    final logins = controller.items.where((row) => row.category == 'login');
    final need = {...controller.weakIds, ...controller.reusedIds}.length;
    final total = logins.length;
    final flagged = controller.items
        .where(
          (row) =>
              controller.weakIds.contains(row.id) ||
              controller.reusedIds.contains(row.id),
        )
        .toList();
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 140),
      ),
      children: [
        KvAuroraLayer(
          featured: true,
          child: GlassPanel(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                KvAuditScoreRing(
                  score: total == 0
                      ? 100
                      : (((total - need) / total) * 100).round(),
                  caption: l10n.okCount((total - need).clamp(0, total)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.auditNeedAttention(need, total == 0 ? 1 : total),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${l10n.weakCount(counts.weak)} · ${l10n.reusedCount(counts.reused)} · ${l10n.okCount((total - need).clamp(0, total))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (flagged.isNotEmpty) ...[
          const SizedBox(height: 12),
          _FixNextCard(
            items: flagged,
            controller: controller,
            expanded: _fixNextOpen,
            onToggle: () => setState(() => _fixNextOpen = !_fixNextOpen),
          ),
        ],
        if (controller.expiringRows.isNotEmpty) ...[
          KvSectionLabel(l10n.expiringSoon),
          KvGroup(
            children: [
              for (final item in controller.expiringRows)
                KvSettingsRow(
                  title: item.title,
                  subtitle: item.expiresAt == null
                      ? l10n.expiringSoon
                      : expiryBadgeLabel(
                          l10n,
                          controller.expiryStatusOf(item.expiresAt!),
                        ),
                  icon: Icons.event_outlined,
                  onTap: () => controller.openItem(item.id),
                ),
            ],
          ),
        ],
        KvSectionLabel(l10n.checksHeading),
        IconTileGrid(
          children: [
            if (show(l10n.auditWeak))
              IconTile(
                icon: Icons.warning_amber_rounded,
                color: Theme.of(context).colorScheme.error,
                label: l10n.auditWeak,
                count: counts.weak,
                onTap: () => controller.openAudit('weak'),
              ),
            if (show(l10n.auditReused))
              IconTile(
                icon: Icons.copy_all_outlined,
                color: KvStatus.of(context).warning,
                label: l10n.auditReused,
                count: counts.reused,
                onTap: () => controller.openAudit('identical'),
              ),
            if (show(l10n.oldPasswords))
              IconTile(
                icon: Icons.schedule_outlined,
                color: KvColors.iconOnCard(
                  KvColors.badgeCard,
                  Theme.of(context).brightness,
                ),
                label: l10n.oldPasswords,
                count: counts.old,
                onTap: () => controller.openAudit('old'),
              ),
            if (show(l10n.twoFaSetUp))
              IconTile(
                icon: Icons.phonelink_lock_outlined,
                color: KvColors.iconOnCard(
                  KvColors.badgeLogin,
                  Theme.of(context).brightness,
                ),
                label: l10n.twoFaSetUp,
                count: counts.totp,
                onTap: () => controller.openAudit('totp'),
              ),
            if (show(l10n.excludedFromAuditRow))
              IconTile(
                icon: Icons.visibility_off_outlined,
                color: KvColors.badgeOther,
                label: l10n.excludedFromAuditRow,
                count: counts.excluded,
                onTap: () => controller.openAudit('excluded'),
              ),
            IconTile(
              icon: Icons.copy_all,
              color: KvColors.badgeNote,
              label: l10n.auditDuplicates,
              count: controller.duplicateGroups.length,
              onTap: controller.openDuplicates,
            ),
            IconTile(
              icon: Icons.password,
              color: KvColors.badgePassword,
              label: l10n.passwordGenerator,
              onTap: () => controller.openAudit('generator'),
            ),
          ],
        ),
      ],
    );
  }
}

class _FixNextCard extends StatelessWidget {
  const _FixNextCard({
    required this.items,
    required this.controller,
    required this.expanded,
    required this.onToggle,
  });

  final List<ItemSummary> items;
  final VaultController controller;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final warning = KvStatus.of(context).warning;
    final reduce = kvReduceMotion(context);
    final duration = reduce ? KvMotion.reducedFade : KvMotion.medium;
    return GlassPanel(
      radius: 22,
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            label: l10n.fixNext,
            child: InkWell(
              key: const Key('fix-next-toggle'),
              onTap: onToggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.fixNext,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Container(
                        key: const Key('fix-next-count'),
                        constraints: const BoxConstraints(minWidth: 24),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: warning.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${items.length}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: warning),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: duration,
            switchInCurve: KvMotion.easeOutStrong,
            switchOutCurve: KvMotion.easeOutStrong,
            transitionBuilder: (child, animation) {
              return kvFadeSlide(
                animation: animation,
                begin: const Offset(0, KvMotion.tabSlide),
                reduceMotion: reduce,
                child: child,
              );
            },
            child: expanded
                ? Column(
                    key: const Key('fix-next-items'),
                    children: [
                      Divider(
                        height: 1,
                        indent: 56,
                        color: scheme.outlineVariant,
                      ),
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 56,
                            color: scheme.outlineVariant,
                          ),
                        KvSettingsRow(
                          title: items[i].title,
                          subtitle: controller.weakIds.contains(items[i].id)
                              ? l10n.weakPassword
                              : l10n.reusedWith(
                                  controller.reusedWith[items[i].id] ??
                                      items[i].title,
                                ),
                          icon: Icons.warning_amber_rounded,
                          trailing: TextButton(
                            onPressed: () => controller.openItem(items[i].id),
                            child: Text(l10n.fixAction),
                          ),
                          onTap: () => controller.openItem(items[i].id),
                        ),
                      ],
                    ],
                  )
                : const SizedBox(
                    key: ValueKey('fix-next-collapsed'),
                    width: double.infinity,
                  ),
          ),
        ],
      ),
    );
  }
}

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const ids = [
      'login',
      'card',
      'identity',
      'note',
      'password',
      'ssh',
      'api',
      'wifi',
    ];
    return ListView(
      children: [
        for (final id in ids)
          ListTile(
            leading: _IconBadge(
              icon: categoryIcon(id),
              color: categoryColor(id),
            ),
            title: Text(categoryLabel(l10n, id)),
            trailing: Icon(_forward(context)),
            onTap: () => controller.chooseCategory(id),
          ),
      ],
    );
  }
}

class ItemForm extends StatefulWidget {
  const ItemForm({
    super.key,
    required this.controller,
    required this.category,
    this.quick = false,
    this.startExpanded = false,
    this.scrollController,
    this.header,
    this.onCancel,
    this.onDirty,
  });

  final VaultController controller;
  final String category;

  /// Short add-sheet form. The edit page leaves this false and shows every field.
  final bool quick;
  final bool startExpanded;
  final ScrollController? scrollController;
  final Widget? header;
  final VoidCallback? onCancel;
  final ValueChanged<bool>? onDirty;

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  final Map<String, TextEditingController> _fields = {};
  final _tags = TextEditingController();
  final _expires = TextEditingController();
  bool _favorite = false;
  bool _excluded = false;
  bool _travelSafe = false;
  Uint8List? _customIcon;
  List<CustomFieldValue> _customFields = [];
  bool _showOptions = false;
  bool _reveal = false;
  bool _more = false;
  final Set<String> _shown = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _more = widget.startExpanded || !widget.quick;
    _loadFields();
  }

  static List<String> quickFields(String category) {
    return switch (category) {
      'login' => const ['title', 'username', 'password', 'url'],
      'card' => const ['title', 'holder', 'number', 'expiry'],
      'note' => const ['title', 'body'],
      'identity' => const ['title', 'first_name', 'last_name', 'email'],
      'password' => const ['title', 'password'],
      'ssh' => const ['title', 'public_key', 'fingerprint'],
      'api' => const ['title', 'provider', 'token'],
      'wifi' => const ['title', 'ssid', 'password', 'security'],
      _ => const ['title'],
    };
  }

  bool get _dirty {
    if (_tags.text.trim().isNotEmpty || _favorite || _excluded) {
      return true;
    }
    for (final controller in _fields.values) {
      if (controller.text.trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  void _noteDirty() {
    widget.onDirty?.call(_dirty);
  }

  bool _secret(String key) {
    return key == 'password' ||
        key == 'number' ||
        key == 'cvv' ||
        key == 'totp' ||
        key == 'pin' ||
        key == 'id_number' ||
        key == 'private_key' ||
        key == 'token';
  }

  bool _visible(String key) {
    return key == 'password' ? _reveal : _shown.contains(key);
  }

  TextInputType _secretKeyboard(String key) {
    return switch (key) {
      'number' || 'cvv' || 'pin' => TextInputType.number,
      'notes' || 'body' => TextInputType.multiline,
      'password' || 'totp' => TextInputType.visiblePassword,
      _ => TextInputType.text,
    };
  }

  void _loadFields() {
    final controller = widget.controller;
    final existing = controller.editing
        ? controller.readOpenItem(includeSecrets: true)
        : null;
    final template = controller.core.fieldTemplate(widget.category);
    for (final field in template) {
      var value = existing == null ? '' : fieldValue(existing, field.key);
      if (field.key == 'password' && controller.generatedDraft != null) {
        value = controller.generatedDraft!;
      }
      _fields[field.key] = TextEditingController(text: value);
    }
    _favorite = existing?.favorite ?? false;
    _excluded = existing?.auditExcluded ?? false;
    _travelSafe = existing?.travelSafe ?? false;
    _customIcon = existing?.customIcon;
    _customFields = [...?existing?.customFields];
    _expires.text = existing?.expiresAt ?? '';
    _tags.text = existing?.tags.join(', ') ?? '';
    _showOptions = controller.showGeneratorOptions;
    _reveal = controller.revealPassword;
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.clear();
      controller.dispose();
    }
    _tags.dispose();
    _expires.dispose();
    super.dispose();
  }

  void _fill() {
    final l10n = AppLocalizations.of(context);
    final chosen = widget.controller.generator;
    if (!chosen.passphrase && !chosen.hasCharacterSet) {
      setState(() => _error = l10n.generatorNeedsSet);
      return;
    }
    HapticFeedback.selectionClick();
    final value = widget.controller.generateUsingSettings();
    _fields['password']?.text = value;
    widget.controller.generatedDraft = value;
    setState(() => _error = null);
  }

  String _wifiSecurityValue() {
    final raw = _fields['security']?.text.trim() ?? '';
    const allowed = ['WPA2/WPA3', 'WPA', 'WEP', 'Open'];
    if (allowed.contains(raw)) {
      return raw;
    }
    return 'WPA2/WPA3';
  }

  Future<void> _scanTotp(BuildContext context) async {
    final parsed = await scanTotpQr(context, widget.controller);
    if (parsed == null || !mounted) {
      return;
    }
    setState(() {
      _fields['totp']?.text = parsed.secret;
      if ((_fields['title']?.text.trim().isEmpty ?? true) &&
          parsed.issuer.isNotEmpty) {
        _fields['title']?.text = parsed.issuer;
      }
      if ((_fields['username']?.text.trim().isEmpty ?? true) &&
          parsed.account.isNotEmpty) {
        _fields['username']?.text = parsed.account;
      }
      _error = null;
    });
    _noteDirty();
  }

  Future<void> _chooseIcon() async {
    final l10n = AppLocalizations.of(context);
    final picked = await widget.controller.runWithAutoLockSuppressed(
      () => FilePicker.pickFile(dialogTitle: l10n.chooseIcon),
    );
    if (picked == null) {
      return;
    }
    final name = picked.name.toLowerCase();
    if (!(name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.webp'))) {
      if (mounted) {
        setState(() => _error = l10n.customIconInvalid);
      }
      return;
    }
    try {
      final bytes = await picked.readAsBytes();
      final icon = widget.controller.core.normalizeCustomIcon(bytes);
      if (mounted) {
        setState(() {
          _customIcon = icon;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = l10n.customIconInvalid);
      }
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final title = _fields['title']?.text.trim() ?? '';
    if (title.isEmpty) {
      setState(() => _error = l10n.titleRequired);
      return;
    }
    final tags = _tags.text
        .split(',')
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList();
    final ok = await widget.controller.saveCurrent(
      ItemInput(
        id: widget.controller.editing ? widget.controller.openItemId : null,
        category: widget.category,
        favorite: _favorite,
        auditExcluded: _excluded,
        tags: tags,
        expiresAt: _expires.text.trim().isEmpty ? null : _expires.text.trim(),
        travelSafe: _travelSafe,
        customIcon: _customIcon,
        customFields: _customFields,
        fields: [
          for (final entry in _fields.entries)
            FieldValue(
              key: entry.key,
              value: entry.value.text,
              sensitive: false,
            ),
        ],
      ),
    );
    if (!ok && mounted) {
      setState(() {});
      return;
    }
    if (widget.quick && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final password = _fields['password']?.text ?? '';
    final hints = [
      for (final key in ['title', 'username', 'email', 'holder'])
        if ((_fields[key]?.text.trim().length ?? 0) >= 3)
          _fields[key]!.text.trim(),
    ];
    final score = password.isEmpty
        ? 0
        : controller.strength(password, hints: hints);
    final primary = quickFields(widget.category);
    final showAll = !widget.quick || _more;
    return ListView(
      controller: widget.scrollController,
      padding: widget.quick
          ? EdgeInsets.fromLTRB(
              16,
              4,
              16,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            )
          : barClearance(
              context,
              const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
            ),
      children: [
        if (widget.header != null) widget.header!,
        _CustomIconPicker(
          title: _fields['title']?.text ?? '',
          category: widget.category,
          icon: _customIcon,
          onChoose: _chooseIcon,
          onRemove: () => setState(() => _customIcon = null),
        ),
        const SizedBox(height: 12),
        for (final entry in _fields.entries)
          if (!autofillHiddenFields.contains(entry.key) &&
              (showAll || primary.contains(entry.key)) &&
              entry.key != 'hidden' &&
              entry.key != 'security') ...[
            TextField(
              controller: entry.value,
              obscureText: _secret(entry.key) && !_visible(entry.key),
              enableIMEPersonalizedLearning: false,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: _secretKeyboard(entry.key),
              minLines: entry.key == 'notes' || entry.key == 'body' ? 2 : 1,
              maxLines: entry.key == 'password' || _secret(entry.key)
                  ? 1
                  : (entry.key == 'notes' || entry.key == 'body' ? 4 : 1),
              decoration: InputDecoration(
                labelText: widget.quick && entry.key == 'url'
                    ? l10n.websiteOrApp
                    : fieldLabel(l10n, entry.key),
                suffixIcon: entry.key == 'totp'
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (totpScanSupported)
                            IconButton(
                              key: const Key('scan-totp'),
                              tooltip: l10n.scanQrCode,
                              onPressed: () => _scanTotp(context),
                              icon: const Icon(Icons.qr_code_scanner),
                            ),
                          IconButton(
                            tooltip: _visible(entry.key)
                                ? l10n.hideField
                                : l10n.showField,
                            onPressed: () => setState(() {
                              if (_shown.contains(entry.key)) {
                                _shown.remove(entry.key);
                              } else {
                                _shown.add(entry.key);
                              }
                            }),
                            icon: Icon(
                              _visible(entry.key)
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ],
                      )
                    : entry.key == 'password' || _secret(entry.key)
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (entry.key == 'password')
                            IconButton(
                              tooltip: l10n.generatePassword,
                              onPressed: _fill,
                              icon: Icon(
                                Icons.shuffle,
                                semanticLabel: l10n.generatePassword,
                              ),
                            ),
                          IconButton(
                            tooltip: entry.key == 'password'
                                ? (_visible(entry.key)
                                      ? l10n.hidePassword
                                      : l10n.showPassword)
                                : (_visible(entry.key)
                                      ? l10n.hideField
                                      : l10n.showField),
                            onPressed: () => setState(() {
                              if (entry.key == 'password') {
                                _reveal = !_reveal;
                              } else if (_shown.contains(entry.key)) {
                                _shown.remove(entry.key);
                              } else {
                                _shown.add(entry.key);
                              }
                            }),
                            icon: Icon(
                              _visible(entry.key)
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ],
                      )
                    : null,
              ),
              onChanged: (_) {
                setState(() {});
                _noteDirty();
              },
            ),
            if (entry.key == 'password' &&
                password.isNotEmpty &&
                (showAll || primary.contains('password'))) ...[
              const SizedBox(height: 8),
              StrengthMeter(
                score: score,
                label: strengthLabel(l10n, password, score),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() => _showOptions = !_showOptions),
                  child: Text(
                    _showOptions
                        ? l10n.hideGeneratorOptions
                        : l10n.generatorOptions,
                  ),
                ),
              ),
              if (_showOptions) ...[
                GeneratorControls(
                  settings: controller.generator,
                  onEdited: () => setState(() {}),
                  onCommit: () {
                    controller.saveGenerator();
                    _fill();
                  },
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _fill,
                    child: Text(l10n.regenerate),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
          ],
        if (widget.category == 'wifi' &&
            (showAll || primary.contains('security'))) ...[
          DropdownButtonFormField<String>(
            initialValue: _wifiSecurityValue(),
            decoration: InputDecoration(labelText: l10n.wifiSecurity),
            items: [
              DropdownMenuItem(
                value: 'WPA2/WPA3',
                child: Text(l10n.wifiSecurityWpa2),
              ),
              DropdownMenuItem(value: 'WPA', child: Text(l10n.wifiSecurityWpa)),
              DropdownMenuItem(value: 'WEP', child: Text(l10n.wifiSecurityWep)),
              DropdownMenuItem(
                value: 'Open',
                child: Text(l10n.wifiSecurityOpen),
              ),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() => _fields['security']?.text = value);
              _noteDirty();
            },
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.wifiHidden),
            subtitle: Text(l10n.wifiHiddenHelp),
            value: (_fields['hidden']?.text ?? '') == 'true',
            onChanged: (value) {
              setState(
                () => _fields['hidden']?.text = value ? 'true' : 'false',
              );
              _noteDirty();
            },
          ),
          const SizedBox(height: 12),
        ],
        if (widget.quick)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _more = !_more),
              icon: Icon(_more ? Icons.expand_less : Icons.expand_more),
              label: Text(_more ? l10n.fewerFields : l10n.moreFields),
            ),
          ),
        if (showAll) ...[
          TextField(
            controller: _tags,
            onChanged: (_) => _noteDirty(),
            decoration: InputDecoration(
              labelText: l10n.tagsField,
              hintText: l10n.tagsHint,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.favorite),
            value: _favorite,
            onChanged: (value) {
              setState(() => _favorite = value);
              _noteDirty();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.excludeFromAudit),
            value: _excluded,
            onChanged: (value) {
              setState(() => _excluded = value);
              _noteDirty();
            },
          ),
          TravelSafeSwitch(
            value: _travelSafe,
            onChanged: (value) {
              setState(() => _travelSafe = value);
              _noteDirty();
            },
          ),
          if (categoryHasExpiry(widget.category)) ...[
            const SizedBox(height: 12),
            ExpiryEditor(
              controller: _expires,
              onChanged: () {
                setState(() {});
                _noteDirty();
              },
            ),
          ],
          if (widget.category == 'ssh')
            TextButton.icon(
              key: const Key('ssh-generate'),
              onPressed: () {
                final pair = widget.controller.core.generateSshEd25519(
                  _fields['comment']?.text ?? '',
                );
                setState(() {
                  _fields['public_key']?.text = pair.publicOpenssh;
                  _fields['private_key']?.text = pair.privateOpenssh;
                  _fields['fingerprint']?.text = pair.fingerprint;
                });
              },
              icon: const Icon(Icons.vpn_key),
              label: Text(l10n.sshGenerate),
            ),
          CustomFieldsEditor(
            fields: _customFields,
            onChanged: (fields) => setState(() => _customFields = fields),
          ),
          if (widget.controller.editing) ...[
            const SizedBox(height: 12),
            if (widget.controller.readOpenItem() != null)
              AttachmentsCard(
                controller: widget.controller,
                item: widget.controller.readOpenItem()!,
              ),
          ],
        ],
        if (_error != null) Text(_error!),
        if (controller.errorToken != null)
          Text(
            explainToken(
              l10n,
              controller.errorToken,
              controller.core.minMasterLength,
            ),
          ),
        const SizedBox(height: 12),
        if (widget.quick)
          Row(
            children: [
              TextButton(onPressed: widget.onCancel, child: Text(l10n.cancel)),
              const Spacer(),
              FilledButton(
                onPressed: controller.busy ? null : _save,
                child: Text(l10n.save),
              ),
            ],
          )
        else
          FilledButton(
            onPressed: controller.busy ? null : _save,
            child: Text(l10n.save),
          ),
      ],
    );
  }
}

/// Add flow that stays on the current screen. Edit keeps [ItemForm] full page.
class AddItemSheet extends StatefulWidget {
  const AddItemSheet({
    super.key,
    required this.controller,
    this.initialCategory,
    this.startWithMore = false,
    this.showDiscard = false,
    this.previewKeyboard = false,
  });

  final VaultController controller;
  final String? initialCategory;
  final bool startWithMore;
  final bool showDiscard;
  final bool previewKeyboard;

  @override
  State<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<AddItemSheet> {
  String? _category;
  var _dirty = false;

  static const _types = [
    'login',
    'card',
    'note',
    'identity',
    'password',
    'wifi',
  ];

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  void _close() {
    Navigator.of(context).maybePop();
  }

  void _askDiscard() {
    if (!_dirty && !widget.showDiscard) {
      _close();
      return;
    }
    kvShowDialog<void>(
      context: context,
      builder: (context) => _DiscardDialog(onDiscard: _close),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final category = _category;
    if (widget.previewKeyboard) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.46,
            child: _panel(context, l10n, light, category, null),
          ),
          const _PreviewKeyboard(),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard > 0 ? keyboard : 88),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: category == null ? 0.46 : 0.74,
        minChildSize: 0.32,
        maxChildSize: 0.9,
        builder: (context, scroll) {
          return _panel(context, l10n, light, category, scroll);
        },
      ),
    );
  }

  Widget _panel(
    BuildContext context,
    AppLocalizations l10n,
    bool light,
    String? category,
    ScrollController? scroll,
  ) {
    final sheet = Theme(
      data: Theme.of(context)
          .copyWith(inputDecorationTheme: kvSheetInputTheme(context)),
      child: GlassPanel(
        radius: 28,
        blur: true,
        overlay: true,
        blurSigma: 24,
        fill: light ? const Color(0xFAFFFFFF) : const Color(0xF5000000),
        padding: EdgeInsets.zero,
        child: category == null
            ? _typeList(context, l10n, scroll)
            : ItemForm(
                controller: widget.controller,
                category: category,
                quick: true,
                startExpanded: widget.startWithMore,
                scrollController: scroll,
                onDirty: (dirty) => _dirty = dirty,
                onCancel: _askDiscard,
                header: Focus(
                  autofocus: true,
                  child: _handle(
                    context,
                    title: category == 'note'
                        ? l10n.categorySecureNote
                        : categoryLabel(l10n, category),
                  ),
                ),
              ),
      ),
    );
    if (!widget.showDiscard) {
      return sheet;
    }
    return Stack(
      children: [
        sheet,
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0x99000000),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _DiscardDialog(onDiscard: _close, embedded: true),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _typeList(
    BuildContext context,
    AppLocalizations l10n,
    ScrollController? scroll,
  ) {
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        _handle(context, title: l10n.addItem),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.3,
          children: [
            for (final id in _types)
              Semantics(
                button: true,
                label: id == 'note'
                    ? l10n.categorySecureNote
                    : categoryLabel(l10n, id),
                child: GlassPanel(
                  radius: 16,
                  pressable: true,
                  blur: true,
                  blurSigma: 16,
                  fill: Theme.of(context).brightness == Brightness.light
                      ? const Color(0xF7FFFFFF)
                      : const Color(0xF21A1A1A),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: InkWell(
                    autofocus: id == 'login',
                    onTap: () => setState(() => _category = id),
                    child: Row(
                      children: [
                        Icon(categoryIcon(id), color: categoryColor(id)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            id == 'note'
                                ? l10n.categorySecureNote
                                : categoryLabel(l10n, id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _handle(BuildContext context, {required String title}) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        const SizedBox(height: 8),
        Semantics(
          label: l10n.sheetHandle,
          child: Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _DiscardDialog extends StatelessWidget {
  const _DiscardDialog({required this.onDiscard, this.embedded = false});

  final VoidCallback onDiscard;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    final panel = GlassPanel(
      radius: 24,
      blur: true,
      overlay: true,
      blurSigma: 24,
      fill: light ? const Color(0xFAFFFFFF) : const Color(0xF5000000),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.discardItemTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text(l10n.discardItemBody),
          const SizedBox(height: 8),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              TextButton(onPressed: onDiscard, child: Text(l10n.discard)),
              FilledButton(
                onPressed: embedded ? () {} : () => Navigator.of(context).pop(),
                child: Text(l10n.keepEditing),
              ),
            ],
          ),
        ],
      ),
    );
    if (embedded) {
      return panel;
    }
    return Dialog(backgroundColor: Colors.transparent, child: panel);
  }
}

class _PreviewKeyboard extends StatelessWidget {
  const _PreviewKeyboard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      width: double.infinity,
      color: const Color(0xFFE8EAEE),
      alignment: Alignment.center,
      child: Text(
        'ABC',
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: const Color(0xFF1A1A1A)),
      ),
    );
  }
}

class _DetailHairline extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

class _DetailMetaRow extends StatelessWidget {
  const _DetailMetaRow({
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _CopyTile extends StatelessWidget {
  const _CopyTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KvPressScale(
      child: GlassPanel(
        radius: 16,
        pressable: true,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (detail != null)
                  Text(detail!, style: kvMono(context, size: 16))
                else
                  Icon(icon),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ItemDetailPage extends StatefulWidget {
  const ItemDetailPage({
    super.key,
    required this.controller,
    this.readOnly = false,
    this.heroTag,
  });

  final VaultController controller;
  final bool readOnly;
  final String? heroTag;

  @override
  State<ItemDetailPage> createState() => _ItemDetailPageState();
}

class _ItemDetailPageState extends State<ItemDetailPage> {
  Timer? _timer;
  bool _reveal = false;
  String? _password;

  @override
  void initState() {
    super.initState();
    if (!widget.controller.settings.hideSensitiveFields) {
      _reveal = true;
      _password = widget.controller.readSecret(
        widget.controller.openItemId ?? '',
        'password',
      );
    }
    final item = widget.controller.readOpenItem();
    if (item != null && fieldValue(item, 'totp').isNotEmpty) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !widget.controller.inForeground) {
          return;
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _password = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final item = controller.readOpenItem();
    if (item == null) {
      return Center(child: Text(l10n.noItems));
    }
    final secret = fieldValue(item, 'totp');
    TotpView? code;
    if (secret.isNotEmpty) {
      try {
        code = controller.totp(secret);
      } catch (_) {
        code = null;
      }
    }
    final reusedTitle = controller.reusedWith[item.id];
    return ListView(
      clipBehavior: Clip.hardEdge,
      padding: barClearance(
        context,
        EdgeInsetsDirectional.fromSTEB(16, 8, 16, widget.readOnly ? 36 : 24),
      ),
      children: [
        Row(
          children: [
            if (widget.heroTag == null)
              ItemBadge(
                title: fieldValue(item, 'title'),
                category: item.category,
                url: fieldValue(item, 'url'),
                customIcon: item.customIcon,
                enabled: controller.settings.websiteIcons,
                epoch: controller.iconEpoch,
                load: controller.icons.load,
              )
            else
              HeroMode(
                enabled: controller.openItemId != null,
                child: Hero(
                  tag: widget.heroTag!,
                  child: ItemBadge(
                    title: fieldValue(item, 'title'),
                    category: item.category,
                    url: fieldValue(item, 'url'),
                    customIcon: item.customIcon,
                    enabled: controller.settings.websiteIcons,
                    epoch: controller.iconEpoch,
                    load: controller.icons.load,
                  ),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fieldValue(item, 'title'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    [
                      categoryLabel(l10n, item.category),
                      if (fieldValue(item, 'url').isNotEmpty)
                        fieldValue(item, 'url').replaceFirst('https://', ''),
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!widget.readOnly)
              IconButton(
                tooltip: l10n.favorite,
                onPressed: controller.toggleFavorite,
                icon: KvFavoriteStar(
                  favorite: item.favorite,
                  color: item.favorite
                      ? KvStatus.of(context).warning
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
          ],
        ),
        if (widget.readOnly && code != null) ...[
          const SizedBox(height: 16),
          GlassPanel(
            radius: 18,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.coverOneTimeCode),
                      Text(
                        formatTotpCode(code.code),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                TotpCountdownRing(
                  remaining: code.secondsRemaining,
                  period: code.period,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (!widget.readOnly)
          Row(
            children: [
              if (fieldValue(item, 'username').isNotEmpty)
                Expanded(
                  child: _CopyTile(
                    icon: Icons.person_outline,
                    label: l10n.copyUsername,
                    onTap: () => controller.copy(
                      fieldValue(item, 'username'),
                      kind: CopyKind.username,
                    ),
                  ),
                ),
              if (fieldValue(item, 'password').isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _CopyTile(
                    icon: Icons.password,
                    label: l10n.copyPassword,
                    onTap: () async {
                      final value =
                          controller.readSecret(item.id, 'password') ?? '';
                      await controller.copy(
                        value,
                        kind: CopyKind.password,
                        itemId: item.id,
                      );
                    },
                  ),
                ),
              ],
              if (code != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _CopyTile(
                    icon: Icons.timer_outlined,
                    label: l10n.copyCode,
                    detail: formatTotpCode(code.code),
                    onTap: () =>
                        controller.copy(code!.code, kind: CopyKind.otp),
                  ),
                ),
              ],
            ],
          ),
        if (reusedTitle != null) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: l10n.samePasswordAs(reusedTitle),
            tone: StatusTone.warn,
            icon: Icons.warning_amber_rounded,
          ),
        ],
        if (item.customFields.isNotEmpty) ...[
          const SizedBox(height: 12),
          CustomFieldsDetail(controller: controller, fields: item.customFields),
        ],
        if (item.expiresAt != null && item.expiresAt!.isNotEmpty) ...[
          const SizedBox(height: 12),
          GlassPanel(
            radius: 22,
            child: ExpiryDetailRow(controller: controller, item: item),
          ),
        ],
        if (!widget.readOnly) ...[
          const SizedBox(height: 12),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TravelSafeSwitch(
              value: item.travelSafe,
              onChanged: controller.toggleOpenTravelSafe,
            ),
          ),
        ],
        const SizedBox(height: 12),
        AttachmentsCard(
          controller: controller,
          item: item,
          editable: !widget.readOnly,
        ),
        const SizedBox(height: 12),
        GlassPanel(
          radius: 22,
          child: Column(
            children: [
              for (final field in item.fields)
                if (field.key != 'title' &&
                    field.key != 'totp' &&
                    field.key != 'android_package' &&
                    field.key != 'android_cert' &&
                    field.key != 'history' &&
                    field.key != 'password_history' &&
                    !(widget.readOnly && field.key == 'notes') &&
                    field.value.isNotEmpty) ...[
                  _valueRow(context, l10n, field),
                  _DetailHairline(),
                ],
              if (!widget.readOnly && item.tags.isNotEmpty) ...[
                _DetailMetaRow(label: l10n.tags, value: item.tags.join(' · ')),
                _DetailHairline(),
              ],
              if (!widget.readOnly &&
                  (item.category == 'login' ||
                      item.category == 'password')) ...[
                _DetailMetaRow(
                  label: l10n.passwordHistory,
                  value: controller.openPasswordHistory().isEmpty
                      ? l10n.passwordHistoryEmpty
                      : l10n.passwordHistoryCount(
                          controller.openPasswordHistory().length,
                        ),
                  trailing: Icon(kvForward(context)),
                  onTap: () => _openHistory(context),
                ),
                _DetailHairline(),
              ],
              if (!widget.readOnly)
                _DetailMetaRow(
                  label: l10n.shareWithContact,
                  value: l10n.shareWithContactHelp,
                  trailing: Icon(kvForward(context)),
                  onTap: controller.openSharing,
                ),
              if (!widget.readOnly && item.category == 'wifi') ...[
                _DetailHairline(),
                _DetailMetaRow(
                  label: l10n.shareViaQr,
                  value: l10n.wifiQrCaption(fieldValue(item, 'ssid')),
                  trailing: Icon(Icons.qr_code_2),
                  onTap: () => showWifiQrDialog(context, controller),
                ),
              ],
            ],
          ),
        ),
        if (!widget.readOnly) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: controller.beginEdit,
                  child: Text(l10n.editItem),
                ),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: () => _confirmDelete(context),
                child: Text(
                  l10n.deleteLogin,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ),
        ],
        if (!widget.readOnly) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              if (controller.vaults.length >= 2)
                TextButton(
                  key: const Key('move-to-vault'),
                  onPressed: () =>
                      showMoveCopySheet(context, controller, copy: false),
                  child: Text(l10n.moveToVault),
                ),
              if (controller.vaults.length >= 2)
                TextButton(
                  key: const Key('copy-to-vault'),
                  onPressed: () =>
                      showMoveCopySheet(context, controller, copy: true),
                  child: Text(l10n.copyToVault),
                ),
              if (item.category == 'ssh') ...[
                TextButton(
                  onPressed: () =>
                      controller.copy(fieldValue(item, 'public_key')),
                  child: Text(l10n.sshCopyPublic),
                ),
                TextButton(
                  onPressed: () =>
                      controller.copy(fieldValue(item, 'fingerprint')),
                  child: Text(l10n.sshCopyFingerprint),
                ),
                TextButton(
                  onPressed: () {
                    final secret =
                        controller.readSecret(item.id, 'private_key') ?? '';
                    controller.copy(secret);
                  },
                  child: Text(l10n.sshCopyPrivate),
                ),
              ],
            ],
          ),
        ],
        if (item.category == 'login') ...[
          const SizedBox(height: 12),
          LinkedPasskeysCard(controller: controller, itemId: item.id),
        ],
      ],
    );
  }

  String _maskCard(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) {
      return '••••';
    }
    return '•••• ${digits.substring(digits.length - 4)}';
  }

  Widget _valueRow(
    BuildContext context,
    AppLocalizations l10n,
    FieldValue field,
  ) {
    final mask =
        widget.controller.settings.hideSensitiveFields &&
        (field.key == 'password' ||
            field.key == 'cvv' ||
            field.key == 'number' ||
            field.key == 'private_key' ||
            field.key == 'token');
    final revealed = widget.readOnly
        ? widget.controller.revealPassword
        : _reveal;
    final hidden = mask && (field.key != 'password' || !revealed);
    final shown = switch (field.key) {
      'password' => hidden ? field.value : (_password ?? field.value),
      'cvv' when hidden => '•••',
      'number' when hidden => _maskCard(field.value),
      'private_key' || 'token' when hidden => '••••••••',
      'hidden' =>
        field.value == 'true' ? l10n.wifiHiddenYes : l10n.wifiHiddenNo,
      _ => field.value,
    };
    final secret =
        field.key == 'password' ||
        field.key == 'username' ||
        field.key == 'url' ||
        field.key == 'number' ||
        field.key == 'cvv';
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fieldLabel(l10n, field.key),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: secret
                      ? TextDirection.ltr
                      : Directionality.of(context),
                  child: field.key == 'password'
                      ? KvSecretText(
                          text: shown,
                          revealed: !hidden,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 16,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                        )
                      : Text(
                          shown,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 16,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                        ),
                ),
              ],
            ),
          ),
          if (!widget.readOnly && field.key == 'password')
            IconButton(
              tooltip: _reveal ? l10n.hidePassword : l10n.showPassword,
              onPressed: () {
                setState(() {
                  _reveal = !_reveal;
                  _password = _reveal
                      ? widget.controller.readSecret(
                          widget.controller.openItemId ?? '',
                          'password',
                        )
                      : null;
                });
              },
              icon: KvRevealIcon(revealed: _reveal),
            ),
          if (!widget.readOnly &&
              (field.key == 'username' || field.key == 'password'))
            IconButton(
              tooltip: field.key == 'username'
                  ? l10n.copyUsername
                  : l10n.copyPassword,
              onPressed: () async {
                final value = field.key == 'password'
                    ? (widget.controller.readSecret(
                            widget.controller.openItemId ?? '',
                            'password',
                          ) ??
                          '')
                    : field.value;
                await widget.controller.copy(
                  value,
                  kind: field.key == 'password'
                      ? CopyKind.password
                      : CopyKind.username,
                  itemId: field.key == 'password'
                      ? widget.controller.openItemId
                      : null,
                );
              },
              icon: const Icon(Icons.copy),
            ),
        ],
      ),
    );
  }

  Future<void> _openHistory(BuildContext context) async {
    await kvShowModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PasswordHistorySheet(controller: widget.controller),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.deleteTitle),
        content: Text(l10n.deleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteLogin),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.deleteOpenItem();
    }
  }
}

class PasswordHistorySheet extends StatefulWidget {
  const PasswordHistorySheet({super.key, required this.controller});

  final VaultController controller;

  @override
  State<PasswordHistorySheet> createState() => _PasswordHistorySheetState();
}

class _PasswordHistorySheetState extends State<PasswordHistorySheet> {
  final Set<int> _revealed = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = widget.controller.openPasswordHistory();
    final light = Theme.of(context).brightness == Brightness.light;
    return GlassPanel(
      radius: 28,
      blur: true,
      overlay: true,
      fill: light ? const Color(0xFAFFFFFF) : const Color(0xF5000000),
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
      child: SafeArea(
        top: false,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l10n.historyPrevious,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text(l10n.passwordHistoryEmpty),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final revealed = _revealed.contains(index);
                    final when = MaterialLocalizations.of(context)
                        .formatMediumDate(
                          DateTime.fromMillisecondsSinceEpoch(
                            entry.replacedMs.toInt(),
                          ),
                        );
                    return Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        12,
                        8,
                        12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.historyReplaced(when),
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    revealed ? entry.password : '••••••••',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: revealed
                                ? l10n.hidePassword
                                : l10n.showPassword,
                            onPressed: () {
                              setState(() {
                                if (revealed) {
                                  _revealed.remove(index);
                                } else {
                                  _revealed.add(index);
                                }
                              });
                            },
                            icon: Icon(
                              revealed
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.copyPassword,
                            onPressed: () => widget.controller.copy(
                              entry.password,
                              kind: CopyKind.password,
                            ),
                            icon: const Icon(Icons.copy),
                          ),
                          TextButton(
                            onPressed: () async {
                              await widget.controller.restoreHistoryPassword(
                                index,
                              );
                              if (context.mounted) {
                                setState(() {});
                              }
                            },
                            child: Text(l10n.restorePassword),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            if (entries.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => _confirmClear(context),
                  child: Text(
                    l10n.clearHistory,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.clearHistoryTitle),
        content: Text(l10n.clearHistoryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.clearHistory),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.clearOpenPasswordHistory();
      if (mounted) {
        setState(() {});
      }
    }
  }
}

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  String _value = '';
  String? _error;
  int _gleam = 0;

  @override
  void initState() {
    super.initState();
    final existing = widget.controller.generatedDraft;
    if (existing != null && existing.isNotEmpty) {
      _value = existing;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
    }
  }

  void _generate() {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final chosen = widget.controller.generator;
    if (!chosen.passphrase && !chosen.hasCharacterSet) {
      setState(() => _error = l10n.generatorNeedsSet);
      return;
    }
    HapticFeedback.selectionClick();
    final value = widget.controller.generateUsingSettings();
    widget.controller.generatedDraft = value;
    setState(() {
      _value = value;
      _error = null;
      _gleam++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      ),
      children: [
        GeneratorControls(
          settings: controller.generator,
          onEdited: () => setState(() {}),
          onCommit: () {
            controller.saveGenerator();
            _generate();
          },
        ),
        if (_error != null) ...[const SizedBox(height: 8), Text(_error!)],
        const SizedBox(height: 8),
        KvGleam(
          play: _gleam,
          child: KvAuroraLayer(
            featured: true,
            child: GlassPanel(
              radius: 22,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: KvScrambleText(
                      value: _value,
                      style: kvMono(context, size: 24, weight: FontWeight.w600),
                    ),
                  ),
                  if (_value.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    StrengthMeter(
                      score: controller.strength(_value),
                      label: strengthLabel(
                        l10n,
                        _value,
                        controller.strength(_value),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: _value.isEmpty
                              ? null
                              : () => controller.copy(
                                  _value,
                                  kind: CopyKind.password,
                                ),
                          child: Text(l10n.copyPassword),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: _generate,
                          child: Text(l10n.regenerate),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.generatedValue,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        if (_value.isNotEmpty) ...[
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final score = controller.strength(_value);
              return StrengthMeter(
                score: score,
                label: strengthLabel(l10n, _value, score),
              );
            },
          ),
        ],
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _value.isEmpty
              ? null
              : () => controller.useGeneratedPassword(_value),
          child: Text(l10n.useInNewLogin),
        ),
      ],
    );
  }
}

typedef _Group = ({String header, List<ItemSummary> rows});

List<_Group> _groups(
  List<ItemSummary> rows,
  bool letters,
  bool pinFavorites,
  String favorites,
) {
  final favorite = pinFavorites
      ? rows.where((row) => row.favorite).toList()
      : const <ItemSummary>[];
  final rest = pinFavorites
      ? rows.where((row) => !row.favorite).toList()
      : rows;
  final grouped = !letters
      ? [if (rest.isNotEmpty) (header: '', rows: rest)]
      : _letters(rest);
  return [
    if (favorite.isNotEmpty) (header: favorites, rows: favorite),
    ...grouped,
  ];
}

List<_Group> _letters(List<ItemSummary> rows) {
  final groups = <String, List<ItemSummary>>{};
  for (final row in rows) {
    final letter = listGroupHeader(row.title);
    groups.putIfAbsent(letter, () => []).add(row);
  }
  return [
    for (final entry in groups.entries) (header: entry.key, rows: entry.value),
  ];
}

class _CustomIconPicker extends StatelessWidget {
  const _CustomIconPicker({
    required this.title,
    required this.category,
    required this.icon,
    required this.onChoose,
    required this.onRemove,
  });

  final String title;
  final String category;
  final Uint8List? icon;
  final VoidCallback onChoose;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Center(
        child: Semantics(
          button: true,
          label: icon == null ? l10n.chooseIcon : l10n.changeIcon,
          child: InkWell(
            key: const Key('custom-icon-picker'),
            customBorder: const CircleBorder(),
            onTap: () => _openMenu(context),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ItemBadge(
                    title: title.isEmpty ? '?' : title,
                    category: category,
                    customIcon: icon,
                    enabled: false,
                    size: 68,
                    load: (_) async => null,
                  ),
                  PositionedDirectional(
                    end: 0,
                    bottom: 0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Icon(
                        Icons.photo_camera_outlined,
                        size: 13,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMenu(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await kvShowDialog<void>(
      context: context,
      builder: (context) => GlassDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.chooseIcon),
              onTap: () {
                Navigator.pop(context);
                onChoose();
              },
            ),
            if (icon != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.hide_image_outlined),
                title: Text(l10n.removeIcon),
                onTap: () {
                  Navigator.pop(context);
                  onRemove();
                },
              ),
          ],
        ),
      ),
    );
  }
}

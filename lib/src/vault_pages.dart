import 'dart:async';

import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/generator_controls.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/settings_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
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
  if (controller.adding) {
    if (controller.draftCategory == null) {
      return l10n.chooseCategory;
    }
    if (controller.editing) {
      return l10n.editItem;
    }
    return controller.draftCategory == 'login' ? l10n.addLogin : l10n.addItem;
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
  if (controller.auditKind != null) {
    return auditLabel(l10n, controller.auditKind!);
  }
  if (controller.settingsPage == SettingsPage.sharing) {
    return sharingScreenTitle(l10n, controller.sharingPane);
  }
  if (controller.settingsPage != null) {
    return settingsLabel(l10n, controller.settingsPage!);
  }
  if (controller.categoryFilter != null) {
    return categoryLabel(l10n, controller.categoryFilter!);
  }
  if (controller.tagFilter != null) {
    return controller.tagFilter!;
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
    _ => key,
  };
}

String auditLabel(AppLocalizations l10n, String kind) {
  return switch (kind) {
    'weak' => l10n.auditWeak,
    'identical' => l10n.auditIdentical,
    'old' => l10n.auditOld,
    'compromised' => l10n.auditCompromised,
    'breached' => l10n.auditBreached,
    'totp' => l10n.auditTotp,
    'excluded' => l10n.auditExcluded,
    _ => l10n.passwordGenerator,
  };
}

String settingsLabel(AppLocalizations l10n, SettingsPage page) {
  return switch (page) {
    SettingsPage.general => l10n.settingsGeneral,
    SettingsPage.security => l10n.settingsSecurity,
    SettingsPage.autofill => l10n.settingsAutofill,
    SettingsPage.sync => l10n.settingsSync,
    SettingsPage.advanced => l10n.settingsAdvanced,
    SettingsPage.about => l10n.settingsAbout,
    SettingsPage.sharing => l10n.sharingMineTitle,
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
    _ => Icons.more_horiz,
  };
}

Color categoryColor(String category) {
  return switch (category) {
    'login' => const Color(0xFF3D7EFF),
    'card' => const Color(0xFFD98A2B),
    'identity' => const Color(0xFF7A5AF5),
    'note' => const Color(0xFF2F9E6B),
    'password' => const Color(0xFF1AA6B7),
    _ => const Color(0xFF8B909A),
  };
}

class VaultBody extends StatelessWidget {
  const VaultBody({
    super.key,
    required this.controller,
    required this.slot,
    required this.desktop,
  });

  final VaultController controller;
  final VaultSlot slot;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    if (slot == VaultSlot.secondary) {
      if (controller.openItemId != null && !controller.adding) {
        return ItemDetailPage(controller: controller);
      }
      return _Hint(controller: controller);
    }
    final preferList =
        slot == VaultSlot.primary &&
        controller.openItemId != null &&
        !controller.adding;
    return _stack(preferList: preferList);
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
    if (controller.openItemId != null && !preferList) {
      return ItemDetailPage(controller: controller);
    }
    if (controller.showingGenerator && !preferList) {
      return GeneratorPage(controller: controller);
    }
    if (controller.auditKind != null && !preferList) {
      if (onlineAudits.contains(controller.auditKind)) {
        return _OnlineLater(kind: controller.auditKind!);
      }
      return ItemListPage(controller: controller, audit: true, showSort: false);
    }
    if (controller.settingsPage != null && !preferList) {
      return SettingsPageBody(controller: controller);
    }
    if ((controller.categoryFilter != null || controller.tagFilter != null) &&
        !preferList) {
      return ItemListPage(controller: controller, audit: false, showSort: true);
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
      return ItemListPage(controller: controller, audit: false, showSort: true);
    }
    return switch (controller.section) {
      VaultSection.items => ItemListPage(
        controller: controller,
        audit: false,
        showSort: true,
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
  });

  final VaultController controller;
  final bool showSort;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
      child: GlassPanel(
        blur: true,
        radius: 16,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(
                  hintText: l10n.searchLabel,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: controller.setQuery,
              ),
            ),
            if (showSort)
              PopupMenuButton<String>(
                tooltip: l10n.sort,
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
          ],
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
  });

  final VaultController controller;
  final bool audit;
  final bool showSort;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.visibleItems(auditList: audit);
    final letters = !controller.sortRecent;
    final groups = _groups(
      rows,
      letters,
      controller.favoritesFirst,
      l10n.favorite,
    );
    return Column(
      children: [
        ItemSearchField(controller: controller, showSort: showSort),
        Expanded(
          child: GlassPanel(
            blur: false,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is OverscrollNotification &&
                    notification.overscroll < 0 &&
                    notification.metrics.pixels <= 0) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  final field = FocusScope.of(context).focusedChild;
                  if (field == null) {
                    // Pulling down at the top moves focus to the search field.
                    FocusScope.of(context).nextFocus();
                  }
                }
                return false;
              },
              child: rows.isEmpty
                  ? Padding(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Center(
                        child: Text(
                          controller.query.isEmpty
                              ? l10n.noItems
                              : l10n.noMatches,
                        ),
                      ),
                    )
                  : CustomScrollView(
                      slivers: [
                        for (final group in groups) ...[
                          if (group.header.isNotEmpty)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _LetterHeader(group.header),
                            ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final item = group.rows[index];
                              return _ItemRow(
                                key: ValueKey(item.id),
                                controller: controller,
                                item: item,
                              );
                            }, childCount: group.rows.length),
                          ),
                        ],
                        SliverPadding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.paddingOf(context).bottom,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({super.key, required this.controller, required this.item});

  final VaultController controller;
  final ItemSummary item;

  @override
  Widget build(BuildContext context) {
    final selected = controller.openItemId == item.id;
    final l10n = AppLocalizations.of(context);
    return Dismissible(
      key: ValueKey('swipe-${item.id}'),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          final secret = controller.readSecret(item.id, 'password');
          if (secret != null && secret.isNotEmpty) {
            await controller.copy(secret);
          }
        } else {
          await controller.toggleFavoriteId(item.id);
          HapticFeedback.selectionClick();
        }
        return false;
      },
      background: ColoredBox(
        color: const Color(0xFF1D5BDB),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 20),
            child: Text(l10n.copyPassword),
          ),
        ),
      ),
      secondaryBackground: ColoredBox(
        color: const Color(0xFF2F6FED),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 20),
            child: Text(l10n.favorite),
          ),
        ),
      ),
      child: PressScale(
        child: ListTile(
          selected: selected,
          leading: _LetterBadge(title: item.title, category: item.category),
          title: Text(item.title),
          subtitle:
              controller.settings.showSubtitles && item.subtitle.isNotEmpty
              ? Text(item.subtitle)
              : null,
          trailing: item.favorite
              ? const Icon(Icons.star, color: Color(0xFFE2B340))
              : null,
          onTap: () => controller.openItem(item.id),
        ),
      ),
    );
  }
}

class _LetterBadge extends StatelessWidget {
  const _LetterBadge({required this.title, required this.category});

  final String title;
  final String category;

  @override
  Widget build(BuildContext context) {
    final letter = title.isEmpty ? '?' : title.characters.first.toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: categoryColor(category),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        letter,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LetterHeader extends SliverPersistentHeaderDelegate {
  _LetterHeader(this.letter);

  final String letter;

  @override
  double get minExtent => 32;

  @override
  double get maxExtent => 32;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            letter,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: scheme.primary),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _LetterHeader oldDelegate) =>
      letter != oldDelegate.letter;
}

class BrowsePage extends StatelessWidget {
  const BrowsePage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final needle = controller.query.trim().toLowerCase();
    final categories = ['login', 'card', 'identity', 'note', 'password', 'more']
        .where((id) => categoryLabel(l10n, id).toLowerCase().contains(needle))
        .toList();
    final tags = controller.tagCounts().where((row) {
      return needle.isEmpty || row.tag.toLowerCase().contains(needle);
    }).toList();
    return Column(
      children: [
        ItemSearchField(controller: controller),
        Expanded(
          child: ListView(
            children: [
              _heading(context, l10n.categories),
              for (final id in categories)
                ListTile(
                  leading: _IconBadge(
                    icon: categoryIcon(id),
                    color: categoryColor(id),
                  ),
                  title: Text(categoryLabel(l10n, id)),
                  subtitle: id == 'more' ? Text(l10n.moreTypesLater) : null,
                  trailing: controller.settings.showItemCounts
                      ? _CountChevron(count: controller.countCategory(id))
                      : Icon(_forward(context)),
                  onTap: () => controller.openCategory(id),
                ),
              _heading(context, l10n.tags),
              if (tags.isEmpty)
                ListTile(title: Text(l10n.noItems))
              else
                for (final tag in tags)
                  ListTile(
                    leading: const _IconBadge(
                      icon: Icons.label_outline,
                      color: Color(0xFF8B909A),
                    ),
                    title: Text(tag.tag),
                    trailing: controller.settings.showItemCounts
                        ? _CountChevron(count: tag.count)
                        : Icon(_forward(context)),
                    onTap: () => controller.openTag(tag.tag),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heading(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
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

class AuditPage extends StatelessWidget {
  const AuditPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final counts = controller.audit;
    final needle = controller.query.trim().toLowerCase();
    bool show(String title) =>
        needle.isEmpty || title.toLowerCase().contains(needle);
    return Column(
      children: [
        ItemSearchField(controller: controller),
        Expanded(
          child: ListView(
            padding: barClearance(
              context,
              const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 24),
            ),
            children: [
              _group(context, l10n.sectionPasswords, [
                if (show(l10n.auditWeak))
                  _tile(
                    context,
                    l10n.auditWeak,
                    '${counts.weak}',
                    'weak',
                    const Color(0xFFE15B64),
                  ),
                if (show(l10n.auditIdentical))
                  _tile(
                    context,
                    l10n.auditIdentical,
                    '${counts.reused}',
                    'identical',
                    const Color(0xFFE2B340),
                  ),
                if (show(l10n.auditOld))
                  _tile(
                    context,
                    l10n.auditOld,
                    '${counts.old}',
                    'old',
                    const Color(0xFFD98A2B),
                  ),
                if (show(l10n.auditCompromised))
                  _tile(
                    context,
                    l10n.auditCompromised,
                    l10n.checkOnlineSoon,
                    'compromised',
                    const Color(0xFF7A5AF5),
                  ),
              ]),
              _group(context, l10n.sectionWebsites, [
                if (show(l10n.auditBreached))
                  _tile(
                    context,
                    l10n.auditBreached,
                    l10n.checkOnlineSoon,
                    'breached',
                    const Color(0xFFE15B64),
                  ),
                if (show(l10n.auditTotp))
                  _tile(
                    context,
                    l10n.auditTotp,
                    '${counts.totp}',
                    'totp',
                    const Color(0xFF2F9E6B),
                  ),
              ]),
              const SizedBox(height: 8),
              _group(context, '', [
                if (show(l10n.auditExcluded))
                  _tile(
                    context,
                    l10n.auditExcluded,
                    '${counts.excluded}',
                    'excluded',
                    const Color(0xFF8B909A),
                  ),
                if (show(l10n.passwordGenerator))
                  _tile(
                    context,
                    l10n.passwordGenerator,
                    '',
                    'generator',
                    const Color(0xFF3D7EFF),
                  ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> tiles) {
    if (tiles.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 640 ? 3 : 2;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    String title,
    String detail,
    String kind,
    Color accent,
  ) {
    final tile = Material(
      color: vaultGlass(context)
          ? Colors.transparent
          : Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => controller.openAudit(kind),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: BorderDirectional(
              start: BorderSide(color: accent, width: 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.expand_more),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return GlassPanel(blur: true, radius: 16, pressable: true, child: tile);
  }
}

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const ids = ['login', 'card', 'identity', 'note', 'password'];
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
  bool _favorite = false;
  bool _excluded = false;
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
        key == 'id_number';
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
        for (final entry in _fields.entries)
          if (!autofillHiddenFields.contains(entry.key) &&
              (showAll || primary.contains(entry.key))) ...[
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
                suffixIcon: entry.key == 'password' || _secret(entry.key)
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

  static const _types = ['login', 'card', 'note', 'identity', 'password'];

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
    showDialog<void>(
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
    final sheet = GlassPanel(
      radius: 28,
      blur: true,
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

class ItemDetailPage extends StatefulWidget {
  const ItemDetailPage({super.key, required this.controller});

  final VaultController controller;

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
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      ),
      children: [
        Row(
          children: [
            _LetterBadge(
              title: fieldValue(item, 'title'),
              category: item.category,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fieldValue(item, 'title'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            IconButton(
              tooltip: l10n.favorite,
              onPressed: controller.toggleFavorite,
              icon: Icon(item.favorite ? Icons.star : Icons.star_border),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(categoryLabel(l10n, item.category)),
        if (item.tags.isNotEmpty) Text(item.tags.join(', ')),
        if (code != null) ...[
          const SizedBox(height: 12),
          Text(l10n.totpCode, style: Theme.of(context).textTheme.labelLarge),
          Text(code.code, style: Theme.of(context).textTheme.headlineMedium),
          Text(l10n.totpRemaining(code.secondsRemaining)),
        ],
        const SizedBox(height: 12),
        for (final field in item.fields)
          if (field.key != 'title' &&
              field.key != 'totp' &&
              field.key != 'android_package' &&
              field.key != 'android_cert' &&
              field.value.isNotEmpty)
            _valueRow(context, l10n, field),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: controller.beginEdit,
          child: Text(l10n.editItem),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _confirmDelete(context),
          child: Text(l10n.deleteLogin),
        ),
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
            field.key == 'number');
    final hidden = mask && (field.key != 'password' || !_reveal);
    final shown = switch (field.key) {
      'password' => hidden ? field.value : (_password ?? field.value),
      'cvv' when hidden => '•••',
      'number' when hidden => _maskCard(field.value),
      _ => field.value,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fieldLabel(l10n, field.key),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(shown),
              ],
            ),
          ),
          if (field.key == 'password')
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
              icon: Icon(_reveal ? Icons.visibility_off : Icons.visibility),
            ),
          if (field.key == 'username' || field.key == 'password')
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
                await widget.controller.copy(value);
              },
              icon: const Icon(Icons.copy),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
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

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  String _value = '';
  String? _error;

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
        Text(
          l10n.generatedValue,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        SelectableText(_value, style: Theme.of(context).textTheme.titleLarge),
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
        FilledButton(onPressed: _generate, child: Text(l10n.generate)),
        const SizedBox(height: 8),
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
  bool favoritesFirst,
  String favorites,
) {
  if (!letters) {
    return [(header: '', rows: rows)];
  }
  if (favoritesFirst) {
    final favorite = rows.where((row) => row.favorite).toList();
    final rest = rows.where((row) => !row.favorite).toList();
    return [
      if (favorite.isNotEmpty) (header: favorites, rows: favorite),
      ..._letters(rest),
    ];
  }
  return _letters(rows);
}

List<_Group> _letters(List<ItemSummary> rows) {
  final groups = <String, List<ItemSummary>>{};
  for (final row in rows) {
    final letter = row.title.isEmpty
        ? '#'
        : row.title.characters.first.toUpperCase();
    groups.putIfAbsent(letter, () => []).add(row);
  }
  return [
    for (final entry in groups.entries) (header: entry.key, rows: entry.value),
  ];
}

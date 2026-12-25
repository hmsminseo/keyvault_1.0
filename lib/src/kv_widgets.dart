import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

enum StatusTone { ok, warn, err, info, neutral }

/// Status pill used by sync, autofill, and sharing.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final glassHi = scheme.surfaceContainerHighest;
    final (Color bg, Color fg, Border? border) = switch (tone) {
      StatusTone.ok => (
        glassHi,
        status.success,
        Border.all(color: scheme.outlineVariant),
      ),
      StatusTone.info => (
        glassHi,
        status.info,
        Border.all(color: scheme.outlineVariant),
      ),
      StatusTone.warn => (
        status.warningContainer,
        status.onWarningContainer,
        null,
      ),
      StatusTone.err => (scheme.errorContainer, scheme.onErrorContainer, null),
      StatusTone.neutral => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        null,
      ),
    };
    return Semantics(
      label: label,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: border,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class KvSectionLabel extends StatelessWidget {
  const KvSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                letterSpacing: 0.6,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Subtle `?` that opens a short plain-language explanation.
class KvHelpButton extends StatelessWidget {
  const KvHelpButton({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.settingHelpTooltip(title),
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(
        Icons.help_outline_rounded,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onPressed: () => showSettingHelp(context, title: title, body: body),
    );
  }
}

Future<void> showSettingHelp(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final l10n = AppLocalizations.of(context);
  return kvShowDialog<void>(
    context: context,
    builder: (context) {
      return GlassDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.gotIt),
          ),
        ],
      );
    },
  );
}

/// Title row with an optional help button that does not steal the parent tap.
class KvTitledHelp extends StatelessWidget {
  const KvTitledHelp({
    super.key,
    required this.title,
    required this.helpTitle,
    required this.helpBody,
    this.style,
  });

  final String title;
  final String helpTitle;
  final String helpBody;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: style)),
        KvHelpButton(title: helpTitle, body: helpBody),
      ],
    );
  }
}

class KvGroup extends StatelessWidget {
  const KvGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      blur: false,
      radius: 22,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 56,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class KvSettingsRow extends StatelessWidget {
  const KvSettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.destructive = false,
    this.helpTitle,
    this.helpBody,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool destructive;
  final String? helpTitle;
  final String? helpBody;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = !enabled
        ? scheme.onSurfaceVariant
        : destructive
        ? scheme.error
        : scheme.onSurface;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: subtitle == null ? 48 : 56),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: color, size: 24),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: color),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
                if (helpTitle != null && helpBody != null)
                  KvHelpButton(title: helpTitle!, body: helpBody!),
                if (onTap != null && trailing == null)
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class KvRadioRow extends StatelessWidget {
  const KvRadioRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? scheme.primary : scheme.outline,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class KvPage extends StatelessWidget {
  const KvPage({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ListView(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            16,
            8,
            16,
            24 + media.padding.bottom + media.viewInsets.bottom,
          ),
      children: children,
    );
  }
}

class KvBanner extends StatelessWidget {
  const KvBanner({
    super.key,
    required this.text,
    this.tone = StatusTone.warn,
    this.icon,
  });

  final String text;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final bg = switch (tone) {
      StatusTone.err => scheme.errorContainer,
      StatusTone.warn => status.warningContainer,
      _ => scheme.surfaceContainerHighest,
    };
    final fg = switch (tone) {
      StatusTone.err => scheme.onErrorContainer,
      StatusTone.warn => status.onWarningContainer,
      _ => scheme.onSurface,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon ?? Icons.info_outline, color: fg, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class KvFilledButton extends StatelessWidget {
  const KvFilledButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
          child: icon == null
              ? Text(label, textAlign: TextAlign.center)
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

IconData kvForward(BuildContext context) {
  return Directionality.of(context) == TextDirection.rtl
      ? Icons.chevron_left
      : Icons.chevron_right;
}

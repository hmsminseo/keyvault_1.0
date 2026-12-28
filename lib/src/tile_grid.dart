import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_shape.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final iconColor = KvColors.iconOnCard(color, Theme.of(context).brightness);
    final innerRadius = concentricRadius(KvRadii.card, KvSpace.xs);
    return VaultCard(
      radius: KvRadii.card,
      pressable: true,
      child: InkWell(
        onTap: onTap,
        customBorder: kvSuperellipse(radius: KvRadii.card),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: KvSpace.iconBox,
                height: KvSpace.iconBox,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: iconColor.withValues(alpha: 0.18),
                  shape: kvSuperellipse(radius: innerRadius),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const Spacer(),
              if (count != null)
                Text(
                  '$count',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IconTileGrid extends StatelessWidget {
  const IconTileGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 900
            ? 4
            : width >= 600
            ? 3
            : 2;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.15,
          children: children,
        );
      },
    );
  }
}

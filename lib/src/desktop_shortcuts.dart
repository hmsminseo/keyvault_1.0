import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/vault_controller.dart';

class DesktopShortcuts extends StatelessWidget {
  const DesktopShortcuts({
    super.key,
    required this.controller,
    required this.child,
  });

  final VaultController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopOs) {
      return child;
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            controller.focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            controller.focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            controller.shortcutNewItem,
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
            controller.shortcutNewItem,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true):
            controller.shortcutLock,
        const SingleActivator(LogicalKeyboardKey.keyL, meta: true):
            controller.shortcutLock,
        const SingleActivator(
          LogicalKeyboardKey.keyC,
          control: true,
          shift: true,
        ): controller.shortcutCopyPassword,
        const SingleActivator(
          LogicalKeyboardKey.keyC,
          meta: true,
          shift: true,
        ): controller.shortcutCopyPassword,
        const SingleActivator(LogicalKeyboardKey.keyC, control: true):
            controller.shortcutCopyPasswordIfNoSelection,
        const SingleActivator(LogicalKeyboardKey.keyC, meta: true):
            controller.shortcutCopyPasswordIfNoSelection,
        const SingleActivator(LogicalKeyboardKey.escape):
            controller.shortcutEscape,
      },
      child: Focus(autofocus: true, child: child),
    );
  }
}

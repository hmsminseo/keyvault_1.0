import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('vault controls live in Settings, not the phone app bar', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    expect(find.byKey(const Key('vault-switcher')), findsNothing);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: false,
    );
    expect(find.byKey(const Key('setting-vaults')), findsOneWidget);
    expect(find.text('Vaults'), findsOneWidget);
    expect(
      find.text('Keep separate vaults, like Personal and Work.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('setting-vaults')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vault-sheet')), findsOneWidget);
    expect(
      find.text(
        'Each vault is a separate locked collection with its own password.',
      ),
      findsOneWidget,
    );
    expect(find.text('Personal'), findsWidgets);
    expect(find.text('Work'), findsOneWidget);
    expect(find.byKey(const Key('vault-new')), findsOneWidget);
    expect(find.text('Add a vault'), findsOneWidget);
    expect(find.byKey(const Key('vault-manage')), findsNothing);
    expect(find.text('Manage vaults'), findsNothing);
    final sheet = tester.widget<Material>(find.byKey(const Key('vault-sheet')));
    expect(sheet.color, const Color(0xFF101012));
    expect(sheet.color!.a, 1);
  });

  testWidgets('mobile Settings hides the Desktop section', (tester) async {
    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: false,
    );
    await tester.scrollUntilVisible(
      find.text('About'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.byKey(const Key('settings-desktop-section')), findsNothing);
    expect(find.byKey(const Key('setting-desktop')), findsNothing);
    expect(find.byKey(const Key('setting-browser-extension')), findsNothing);
    expect(find.text('Browser Extension'), findsNothing);
    expect(find.text('Window, idle lock, clipboard, and tray'), findsNothing);
  });

  testWidgets('desktop Settings keeps the Desktop section', (tester) async {
    debugDesktopHostOverride = true;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: false,
      size: const Size(1280, 800),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-browser-extension')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('settings-desktop-section')), findsOneWidget);
    expect(find.byKey(const Key('setting-desktop')), findsOneWidget);
    expect(find.byKey(const Key('setting-browser-extension')), findsOneWidget);
    expect(find.text('Browser Extension'), findsOneWidget);
  });

  testWidgets('desktop sidebar has no vault switcher', (tester) async {
    debugDesktopHostOverride = true;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-desktop',
      light: false,
      size: const Size(1280, 800),
    );
    expect(find.byKey(const Key('vault-switcher')), findsNothing);
    expect(find.text('Deploy key'), findsWidgets);
  });

  testWidgets('vault screen is opaque in light theme', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: true,
    );
    await tester.tap(find.byKey(const Key('setting-vaults')));
    await tester.pumpAndSettle();
    final sheet = tester.widget<Material>(find.byKey(const Key('vault-sheet')));
    expect(sheet.color, Colors.white);
    expect(sheet.color!.a, 1);
    expect(
      find.text(
        'Each vault is a separate locked collection with its own password.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('create vault dialog background is fully opaque', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: false,
    );
    await tester.tap(find.byKey(const Key('setting-vaults')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vault-new')));
    await tester.pumpAndSettle();
    final dialog = tester.widget<AlertDialog>(
      find.byKey(const Key('vault-create-dialog')),
    );
    expect(dialog.backgroundColor, const Color(0xFF101012));
    expect(dialog.backgroundColor!.a, 1);
  });

  testWidgets('custom fields and SSH detail are visible', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'v27-custom', light: true);
    expect(find.text('Deploy key'), findsWidgets);
    expect(find.text('Custom fields'), findsWidgets);
    expect(find.text('Host'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Copy public key'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Copy public key'), findsOneWidget);
  });

  testWidgets('SSH and API categories appear in the picker', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'v27-add', light: true);
    expect(find.text('SSH Key'), findsOneWidget);
    expect(find.text('API Token'), findsOneWidget);
  });

  testWidgets('no AppBar checkbox on All Items, Settings, Browse, or Audit', (
    tester,
  ) async {
    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    expect(find.byKey(const Key('select-items')), findsNothing);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);
    expect(find.byType(Checkbox), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-items')), findsNothing);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);

    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-items')), findsNothing);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);

    await tester.tap(find.text('Audit'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-items')), findsNothing);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);
  });

  testWidgets('long-press selects an item and shows per-item checkboxes', (
    tester,
  ) async {
    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    expect(find.byKey(const Key('select-items')), findsNothing);
    await tester.longPress(find.text('Example Bank'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bulk-count')), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('bulk-count')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1',
    );
    expect(find.byKey(const Key('bulk-tag')), findsOneWidget);
    expect(find.byKey(const Key('bulk-cancel')), findsOneWidget);
    expect(find.byKey(const Key('bulk-bar')), findsOneWidget);
    expect(find.byKey(const Key('vault-bar')), findsNothing);
    expect(find.byType(Checkbox), findsWidgets);
    final searchBottom = tester.getBottomLeft(find.byType(TextField).first).dy;
    final firstItemTop = tester.getTopLeft(find.text('Example Bank')).dy;
    final bulkTop = tester.getTopLeft(find.byKey(const Key('bulk-bar'))).dy;
    expect(firstItemTop, greaterThan(searchBottom));
    expect(bulkTop, greaterThan(firstItemTop));
    final bulkRect = tester.getRect(find.byKey(const Key('bulk-bar')));
    expect(bulkRect.left, greaterThanOrEqualTo(16));
    expect(bulkRect.right, lessThanOrEqualTo(412 - 16));
    expect(bulkRect.height, lessThanOrEqualTo(56));
    final moveCenter = tester.getCenter(find.byKey(const Key('bulk-move'))).dy;
    final doneCenter = tester
        .getCenter(find.byKey(const Key('bulk-cancel')))
        .dy;
    expect((moveCenter - doneCenter).abs(), lessThan(2));
    final barMaterial = tester.widget<Material>(
      find.byKey(const Key('bulk-bar')),
    );
    expect(barMaterial.color, const Color(0xFF101012));
    expect(barMaterial.color!.a, 1);
    expect(
      find.descendant(
        of: find.byKey(const Key('bulk-bar')),
        matching: find.byKey(const Key('bulk-move')),
      ),
      findsOneWidget,
    );
    final bankBox = tester.widget<Checkbox>(
      find.descendant(
        of: find.ancestor(
          of: find.text('Example Bank'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    expect(bankBox.value, isTrue);

    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('bulk-count')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '2',
    );
    final mailBox = tester.widget<Checkbox>(
      find.descendant(
        of: find.ancestor(
          of: find.text('Mail'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    expect(mailBox.value, isTrue);

    await tester.tap(find.byKey(const Key('bulk-cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byKey(const Key('bulk-tag')), findsNothing);
    expect(find.byKey(const Key('bulk-bar')), findsNothing);
    expect(find.byKey(const Key('vault-bar')), findsOneWidget);
    expect(find.byKey(const Key('select-items')), findsNothing);
  });

  testWidgets('deselecting the last item exits selection mode', (tester) async {
    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    await tester.longPress(find.text('Example Bank'));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsWidgets);
    await tester.tap(find.text('Example Bank'));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byKey(const Key('bulk-cancel')), findsNothing);
  });

  testWidgets('emergency kit asks for the master password', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-kit-lock',
      light: true,
    );
    expect(find.byKey(const Key('emergency-kit')), findsOneWidget);
    expect(find.byKey(const Key('emergency-kit-password')), findsOneWidget);
  });

  testWidgets('vault list count matches the active vault live item count', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-settings-vaults',
      light: false,
    );
    expect(find.text('Search 11 items'), findsNothing);
    await tester.tap(find.byKey(const Key('setting-vaults')));
    await tester.pumpAndSettle();
    expect(find.text('11 items'), findsWidgets);
    expect(find.text('3 items'), findsNothing);
    expect(find.text('항목 0개'), findsNothing);
  });
}

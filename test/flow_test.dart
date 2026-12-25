import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/rust/frb_generated.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:keyvault/src/vault_pages.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await RustLib.init();
  });

  testWidgets('create, generate a login, lock, unlock, search, and delete', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-flow');
    addTearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });
    const size = Size(412, 915);
    await tester.binding.setSurfaceSize(size);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: RustVaultCore(),
        settings: SettingsStore.memory(),
        biometrics: UnavailableBiometric(),
        vaultPath: '${dir.path}/vault.keyvault',
        lightOnly: true,
        trackIdle: false,
        motion: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.tap(find.text("I'm new"));
    await tester.pump();

    const master = 'Screenshot-demo-password-1';
    await tester.enterText(find.byType(TextField).at(0), master);
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), master);
    await tester.pump();
    await tester.tap(find.text('Create vault'));
    await tester.pump();
    await tester.tap(find.text('Not now'));
    await _until(tester, find.text('All Items'));
    expect(find.text('All Items'), findsWidgets);

    await tester.tap(find.byTooltip('Add item'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 560));
    await tester.tap(find.text('Login'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 560));
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AddItemSheet),
            matching: find.byType(TextField),
          )
          .first,
      'Flow Bank',
    );
    await tester.tap(find.byTooltip('Generate password'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Save'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Save'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Flow Bank'), findsWidgets);

    if (find.byTooltip('Back').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
    }
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.tap(find.text('Lock now'));
    await tester.pump();
    expect(find.text('Unlock'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, master);
    await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
    await _until(tester, find.text('All Items'));
    await tester.pump(const Duration(milliseconds: 520));
    expect(find.text('All Items'), findsWidgets);

    await tester.tap(find.text('All Items'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText).first, 'Flow');
    await tester.pump();
    expect(find.text('Flow Bank'), findsWidgets);

    await tester.tap(find.text('Flow Bank'));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.tap(find.text('Delete').last);
    await tester.pump();
    expect(find.text('Flow Bank'), findsNothing);
  });
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
}

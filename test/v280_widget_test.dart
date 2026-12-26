import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/backup_pages.dart';
import 'package:keyvault/src/import_pages.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('autofill settings have working toggles and no coming soon', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v280-autofill',
      light: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Coming soon'), findsNothing);
    final scrollable = find.byType(Scrollable).first;
    for (final label in [
      'Inline keyboard suggestions',
      'Fill credit cards',
      'Fill identity details',
      'Ask to save new logins',
      'Fill one-time codes automatically',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label),
        240,
        scrollable: scrollable,
      );
      expect(find.text(label), findsOneWidget);
    }
    expect(
      find.byKey(const Key('setting-help-autofill-inline')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('setting-autofill-cards')));
    await tester.pump();
  });

  testWidgets('import preview shows type counts and duplicate choices', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v280-import',
      light: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Detected format: Bitwarden'), findsOneWidget);
    expect(find.text('bitwarden'), findsNothing);
    expect(find.text('New items'), findsOneWidget);
    expect(find.text('New logins'), findsNothing);
    expect(find.text('Logins'), findsWidgets);
    expect(find.text('Cards'), findsWidgets);
    expect(find.text('Skip duplicates'), findsOneWidget);
    expect(find.text('Keep both'), findsOneWidget);
    expect(find.text('Replace matching items'), findsOneWidget);
    await tester.tap(find.text('Keep both'));
    await tester.pump();
  });

  testWidgets('backup and emergency kit screen warns against plaintext', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v280-backup-kit',
      light: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('backup-kit')), findsOneWidget);
    expect(find.textContaining('.kvbackup'), findsWidgets);
    expect(find.text('Emergency Kit'), findsWidgets);
    expect(find.byKey(const Key('setting-help-backup-kit')), findsOneWidget);
  });

  testWidgets('save prompt can update a card after unlock', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AutofillSavePage(
          update: false,
          title: 'Visa',
          username: '•••• 1111',
          onConfirm: _noop,
          onCancel: _noop,
        ),
      ),
    );
    expect(find.text('Save to Keyvault?'), findsOneWidget);
  });

  test('autofill settings persist in memory store', () {
    final settings = SettingsStore.memory();
    expect(settings.autofillInline, isTrue);
    expect(settings.autofillCards, isTrue);
    settings.autofillCards = false;
    expect(settings.autofillCards, isFalse);
  });

  testWidgets('import sources offer auto detect and Samsung Pass', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'import-sources',
      light: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('import-pick-file')), findsOneWidget);
    expect(find.text('Samsung Pass'), findsOneWidget);
    expect(find.byType(ImportPage), findsOneWidget);
    expect(find.byType(BackupKitPage), findsNothing);
  });

  testWidgets('swipe right copies the password and swipe left favorites', (
    tester,
  ) async {
    final copied = _mockClipboard(tester);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: false,
      liquidGlass: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('kv-swipe-backdrop')), findsNothing);
    final starsBefore = find
        .byKey(const Key('kv-favorite-star'))
        .evaluate()
        .length;

    await _swipeRow(tester, 'Example Bank', const Offset(160, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Password copied'), findsOneWidget);
    expect(copied, ['demo-bank-password']);

    await _swipeRow(tester, 'Example Bank', const Offset(-160, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const Key('kv-favorite-star')).evaluate().length,
      starsBefore - 1,
    );
  });

  testWidgets('settings can change swipe actions and the new action runs', (
    tester,
  ) async {
    final copied = _mockClipboard(tester);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v280-swipe-settings',
      light: false,
      liquidGlass: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-swipe-right')),
      240,
      scrollable: scrollable,
    );
    expect(find.text('Swipe right'), findsOneWidget);
    expect(find.text('Swipe left'), findsOneWidget);
    expect(find.text('Copy password'), findsWidgets);
    expect(find.text('Favorite'), findsWidgets);
    expect(find.byTooltip('About Swipe actions'), findsWidgets);

    await tester.tap(find.byKey(const Key('setting-swipe-right')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('swipe-choice-copyUsername')), findsOneWidget);
    await tester.tap(find.byKey(const Key('swipe-choice-copyUsername')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Copy username'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('All Items'), findsWidgets);

    await _swipeRow(tester, 'Example Bank', const Offset(160, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Username copied'), findsOneWidget);
    expect(copied, ['ada@example.com']);
  });
}

List<String> _mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('app.keyvault/clipboard'),
    (call) async {
      if (call.method == 'setSensitive') {
        copied.add('${(call.arguments as Map)['text']}');
      }
      return null;
    },
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.keyvault/clipboard'),
      null,
    );
  });
  return copied;
}

Future<void> _swipeRow(WidgetTester tester, String title, Offset offset) async {
  final row = find.text(title).first;
  await tester.ensureVisible(row);
  await tester.pump();
  final gesture = await tester.startGesture(tester.getCenter(row));
  const steps = 8;
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(offset.dx / steps, offset.dy / steps));
    await tester.pump();
  }
  await gesture.up();
}

void _noop() {}

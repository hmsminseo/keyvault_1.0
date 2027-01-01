import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/settings_store.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:keyvault/src/kv_shape.dart';
import 'package:keyvault/src/kv_slider.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_segmented.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({required Widget home, bool reduceMotion = false}) {
  return MaterialApp(
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: home,
  );
}

void main() {
  test('old glass preferences load without crashing and stay off', () async {
    SharedPreferences.setMockInitialValues({
      'theme': 'glass',
      'liquid_glass': 'yes',
      'reduce_transparency': 1,
    });
    final settings = await SettingsStore.load();
    expect(settings.theme, AppThemeChoice.dark);
    expect(settings.liquidGlass, isFalse);
    expect(settings.reduceTransparency, isFalse);
  });

  test('concentric radius subtracts padding and clamps at zero', () {
    expect(concentricRadius(22, 8), 14);
    expect(concentricRadius(8, 12), 0);
  });

  test('provisional contrast tokens meet WCAG AA', () {
    expect(
      contrastRatio(KvColors.lightOutline, KvColors.lightSurface),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      contrastRatio(KvStatus.light.track, KvColors.lightSurface),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      contrastRatio(KvStatus.dark.track, KvColors.darkSurfaceHigh),
      greaterThanOrEqualTo(3.0),
    );
    for (final badge in [
      KvColors.badgeLogin,
      KvColors.badgeCard,
      KvColors.badgeIdentity,
      KvColors.badgeNote,
      KvColors.badgePassword,
      KvColors.badgeOther,
    ]) {
      expect(
        contrastRatio(const Color(0xFFFFFFFF), badge),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(
          KvColors.iconOnCard(badge, Brightness.dark),
          KvColors.darkSurfaceHigh,
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('a press changes scale and skips scale under Reduce Motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(
          body: Center(
            child: KvPressScale(
              child: SizedBox(
                key: Key('press-target'),
                width: 80,
                height: 40,
                child: ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('press-target'))),
    );
    await tester.pump();
    await tester.pump(KvMotion.press);
    final pressed = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(pressed.transform.storage[0], closeTo(KvMotion.pressScale, 0.001));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final released = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(released.transform.storage[0], closeTo(1, 0.02));

    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const Scaffold(
          body: Center(
            child: KvPressScale(
              child: SizedBox(
                key: Key('press-target'),
                width: 80,
                height: 40,
                child: ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );
    final reduced = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('press-target'))),
    );
    await tester.pump();
    final instant = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(instant.transform.storage[0], closeTo(1, 0.001));
    await reduced.up();
    await tester.pump();
    final instantReleased = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(instantReleased.transform.storage[0], closeTo(1, 0.001));
  });

  testWidgets('a slider drag changes the value immediately', (tester) async {
    var value = 20.0;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return KvSlider(
                    key: const Key('polish-slider'),
                    value: value,
                    min: 8,
                    max: 64,
                    divisions: 56,
                    onChanged: (next) => setState(() => value = next),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final slider = find.byKey(const Key('polish-slider'));
    final box = tester.getRect(slider);
    final gesture = await tester.startGesture(box.center);
    await gesture.moveBy(const Offset(48, 0));
    await tester.pump();
    expect(value, greaterThan(20));
    await gesture.up();
    await tester.pump();
    expect(find.byType(Slider), findsOneWidget);
    expect(tester.getSemantics(find.byType(Slider)), isNotNull);
  });

  testWidgets('list labels stay clear of the add button', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: true,
      liquidGlass: false,
    );
    await tester.pumpAndSettle();
    final add = tester.getRect(find.byTooltip('Add item'));
    final viewport = tester.getRect(find.byType(ListView).last);
    for (final element in find.byType(Text).evaluate()) {
      final box = element.renderObject as RenderBox?;
      if (box == null || !box.hasSize) {
        continue;
      }
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final visible = rect.intersect(viewport);
      if (visible.isEmpty) {
        continue;
      }
      expect(
        visible.overlaps(add),
        isFalse,
        reason: '${(element.widget as Text).data} paints under the add button',
      );
    }
    final bar = tester.widget<Material>(find.byKey(const Key('vault-bar')));
    final shape = bar.shape! as NotchedPillBorder;
    expect(shape.side.width, 1);
  });

  testWidgets('slider keeps keyboard and RTL semantics', (tester) async {
    var value = 0.4;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return KvSlider(
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(Slider));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(value, isNot(0.4));
  });

  testWidgets('segmented control tap changes the selection', (tester) async {
    var selected = false;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return KvSegmented<bool>(
                segments: const [
                  KvSegment(value: false, label: 'Password'),
                  KvSegment(value: true, label: 'Passphrase'),
                ],
                selected: selected,
                onChanged: (value) => setState(() => selected = value),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Passphrase'));
    await tester.pump();
    expect(selected, isTrue);
    final semantics = tester.getSemantics(find.text('Passphrase'));
    expect(semantics.flagsCollection.isSelected, Tristate.isTrue);
  });

  testWidgets('settings generator and audit cards paint a surface', (
    tester,
  ) async {
    for (final screen in ['settings', 'generator', 'audit']) {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: screen,
        light: true,
        liquidGlass: false,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('vault-solid-card'), skipOffstage: false),
        findsWidgets,
        reason: '$screen should paint a card surface when glass is off',
      );
    }
  });

  testWidgets('key-shield logo is drawn without a colour filter', (
    tester,
  ) async {
    for (final screen in ['settings', 'unlock']) {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: screen,
        light: true,
        liquidGlass: false,
      );
      await tester.pumpAndSettle();
      final logo = find.image(
        const AssetImage('assets/brand/c3_key_shield.png'),
      );
      expect(logo, findsWidgets);
      expect(
        find.ancestor(of: logo, matching: find.byType(ColorFiltered)),
        findsNothing,
      );
    }
  });

  testWidgets('generator shows a single strength meter', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'generator',
      light: true,
      liquidGlass: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Generated value'), findsNothing);
    expect(find.byType(StrengthMeter), findsOneWidget);
  });

  testWidgets('security card keeps biometric hide and key storage', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'security',
      light: true,
      liquidGlass: false,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Biometric unlock'), 240);
    await tester.pumpAndSettle();
    expect(
      find.text('Travel and reminders', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Security', skipOffstage: false), findsWidgets);
    expect(find.text('Biometric unlock'), findsOneWidget);
    expect(find.text('Hide sensitive fields'), findsOneWidget);
    expect(find.text('Key storage'), findsOneWidget);
    final travel = tester
        .getTopLeft(find.text('Travel Mode', skipOffstage: false))
        .dy;
    final security = tester
        .getTopLeft(find.text('Security', skipOffstage: false).last)
        .dy;
    final biometric = tester.getTopLeft(find.text('Biometric unlock')).dy;
    expect(travel, lessThan(security));
    expect(security, lessThan(biometric));
  });

  testWidgets('list screenshot setup turns website icons on', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: true,
      liquidGlass: false,
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      if (find.byKey(const Key('item-badge-icon')).evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 16)),
      );
    }
    expect(find.byKey(const Key('item-badge-icon')), findsWidgets);
  });
}

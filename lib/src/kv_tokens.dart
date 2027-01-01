import 'package:material_ui/material_ui.dart';

/// Direction C colour, type, spacing, radius, and motion tokens.
///
/// Values Dieter set in the 2026-12-29 1.0 polish delta are final. A few
/// supporting numbers that he did not name stay marked provisional.
class KvColors {
  const KvColors._();

  static const darkPrimary = Color(0xFFE8E8E8);
  static const darkOnPrimary = Color(0xFF000000);
  static const darkSecondaryContainer = Color(0xFF2E2E2E);
  static const darkOnSecondaryContainer = Color(0xFFFFFFFF);
  static const darkSurface = Color(0xFF000000);
  static const darkSurfaceHigh = Color(0xFF1A1A1A);
  static const darkSurfaceHighest = Color(0xFF242424);
  static const darkOnSurface = Color(0xFFFFFFFF);
  static const darkOnSurfaceVariant = Color(0xFFC8C8C8);
  static const darkOutline = Color(0xFF8A8A8A);
  static const darkOutlineVariant = Color(0xFF333333);
  static const darkError = Color(0xFFFFB4AB);
  static const darkErrorContainer = Color(0xFF3B1214);
  static const darkOnErrorContainer = Color(0xFFFFDAD6);

  static const lightPrimary = Color(0xFF1A1A1A);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightSecondaryContainer = Color(0xFFE6E8EE);
  static const lightOnSecondaryContainer = Color(0xFF12141C);
  static const lightSurface = Color(0xFFF4F6FA);
  static const lightSurfaceHigh = Color(0xFFFFFFFF);
  static const lightSurfaceHighest = Color(0xFFF0F2F6);
  static const lightOnSurface = Color(0xFF12141C);
  static const lightOnSurfaceVariant = Color(0xFF44474F);
  static const lightOutline = Color(0xFF74777F);
  static const lightOutlineVariant = Color(0xFFDADCE2);
  static const lightError = Color(0xFFBA1A1A);
  static const lightErrorContainer = Color(0xFFFFDAD6);
  static const lightOnErrorContainer = Color(0xFF410002);

  static const badgeLogin = Color(0xFF1E6AFF);
  static const badgeCard = Color(0xFFA4671D);
  static const badgeIdentity = Color(0xFF7858F5);
  static const badgeNote = Color(0xFF27845A);
  static const badgePassword = Color(0xFF14808D);
  static const badgeOther = Color(0xFF6F7580);

  /// Icon inks for Dark cards. Badge fills stay put so white letters keep
  /// 4.5:1; these lighter inks keep category icons at 4.5:1 on `#101012`.
  static const badgeLoginOnDark = Color(0xFF6EA2FF);
  static const badgeCardOnDark = Color(0xFFD4A05A);
  static const badgeIdentityOnDark = Color(0xFFA894FF);
  static const badgeNoteOnDark = Color(0xFF4CB888);
  static const badgePasswordOnDark = Color(0xFF3DB8C4);
  static const badgeOtherOnDark = Color(0xFFA8AEB8);

  static const scrimDark = Color(0xA6000000);
  static const scrimLight = Color(0x6612141C);

  static const darkBar = Color(0xFF1A1A1A);
  static const lightBar = Color(0xFFFFFFFF);
  static const darkCardEdge = Color(0xFF333333);
  static const lightCardEdge = Color(0x00000000);
  static const darkBarEdge = Color(0xFF333333);
  static const lightBarEdge = Color(0xFFDADCE2);
  static const darkHairline = Color(0xFF333333);
  static const lightHairline = Color(0xFFDADCE2);
  static const lightCardShadowNear = Color(0x0F12141C);
  static const lightCardShadowFar = Color(0x0D12141C);
  static const lightBarShadow = Color(0x1412141C);

  /// Category icon colour that meets 4.5:1 on the current card fill.
  static Color iconOnCard(Color badge, Brightness brightness) {
    if (brightness == Brightness.light) {
      return badge;
    }
    if (badge == badgeLogin) return badgeLoginOnDark;
    if (badge == badgeCard) return badgeCardOnDark;
    if (badge == badgeIdentity) return badgeIdentityOnDark;
    if (badge == badgeNote) return badgeNoteOnDark;
    if (badge == badgePassword) return badgePasswordOnDark;
    if (badge == badgeOther) return badgeOtherOnDark;
    return badge;
  }
}

/// Radii from the 1.0 polish delta. Superellipse corners use these 1:1.
class KvRadii {
  const KvRadii._();

  static const card = 22.0;
  static const cardInset = 12.0;
  static const cardNested = 10.0;
  static const group = 22.0;
  static const sheet = 28.0;
  static const sheetInset = 16.0;
  static const sheetNested = 12.0;
  static const dialog = 24.0;
  static const menu = 12.0;
  static const field = 16.0;
  static const badge = 10.0;
  static const chip = 12.0;
  static const fab = 18.0;
  static const tile = 20.0;
  static const tileIcon = 12.0;
  static const overlay = 28.0;
  static const segmentTrack = 24.0;
  static const segmentInset = 4.0;
  static const segmentThumb = 20.0;
}

/// Spacing. Card inset 12 and sheet inset 16 are from the polish delta.
class KvSpace {
  const KvSpace._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const tilePad = 14.0; // provisional
  static const iconBox = 40.0; // provisional
}

/// Slider chrome from the 1.0 polish delta.
class KvSliderTokens {
  const KvSliderTokens._();

  static const touchHeight = 48.0;
  static const trackHeight = 6.0;
  static const trackRadius = 3.0;
  static const thumbRadius = 12.0;
  static const thumbGapRing = 3.0;
  static const overlayRadius = 20.0;
  static const haloOpacity = 0.14;
  static const detentDot = 4.0;
  static const detents = <int>[16, 20, 32];
}

/// Card and bar shadows from the 1.0 polish delta.
class KvShadows {
  const KvShadows._();

  static const cardLight = <BoxShadow>[
    BoxShadow(
      color: KvColors.lightCardShadowNear,
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
    BoxShadow(
      color: KvColors.lightCardShadowFar,
      offset: Offset(0, 4),
      blurRadius: 12,
    ),
  ];

  static const barLight = <BoxShadow>[
    BoxShadow(
      color: KvColors.lightBarShadow,
      offset: Offset(0, 4),
      blurRadius: 14,
    ),
  ];
}

class KvMotion {
  const KvMotion._();

  static const press = Duration(milliseconds: 90);
  static const pressRelease = Duration(milliseconds: 220);
  static const short = Duration(milliseconds: 200);
  static const shortLong = Duration(milliseconds: 240);
  static const medium = Duration(milliseconds: 380);
  static const long = Duration(milliseconds: 520);
  static const copyFeedback = Duration(milliseconds: 1400);
  static const meterFill = Duration(milliseconds: 380);
  static const reducedCrossfade = Duration(milliseconds: 120);
  static const reducedPressFade = Duration(milliseconds: 120);
  static const reducedFade = Duration(milliseconds: 150);
  static const pageEnter = Duration(milliseconds: 460);
  static const pageExit = Duration(milliseconds: 360);
  static const tabSwitch = Duration(milliseconds: 360);
  static const barEnter = Duration(milliseconds: 340);
  static const barExit = Duration(milliseconds: 240);
  static const checkbox = Duration(milliseconds: 220);
  static const dialog = Duration(milliseconds: 340);
  static const dialogExit = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 400);
  static const sheetExit = Duration(milliseconds: 320);
  static const unlock = Duration(milliseconds: 460);
  static const unlockBurst = Duration(milliseconds: 600);
  static const listEnter = Duration(milliseconds: 280);
  static const listStagger = Duration(milliseconds: 42);
  static const chipGlide = Duration(milliseconds: 340);
  static const qrSweep = Duration(milliseconds: 1600);
  static const qrBreath = Duration(milliseconds: 1400);
  static const qrLock = Duration(milliseconds: 220);
  static const totpSweep = Duration(milliseconds: 1000);
  static const checkPop = Duration(milliseconds: 240);
  static const aura = Duration(milliseconds: 3800);
  static const shake = Duration(milliseconds: 480);
  static const scramble = Duration(milliseconds: 340);
  static const strength = Duration(milliseconds: 360);
  static const auditRing = Duration(milliseconds: 900);
  static const favoritePop = Duration(milliseconds: 240);
  static const emptyFloat = Duration(milliseconds: 3400);
  static const syncSpin = Duration(milliseconds: 1200);
  static const gleam = Duration(milliseconds: 340);
  static const reveal = Duration(milliseconds: 360);

  static const standard = Cubic(0.2, 0, 0, 1);
  static const standardDecelerate = Cubic(0, 0, 0, 1);
  static const pressStateLayer = 0.10;
  static const emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1);
  static const emphasizedAccelerate = Cubic(0.3, 0, 0.8, 0.15);
  static const easeOutStrong = Cubic(0.22, 1.0, 0.36, 1.0);
  static const easeOutSnappy = Cubic(0.16, 1.0, 0.3, 1.0);
  static const sheetCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  static const pressScale = 0.97;
  static const dialogScale = 0.92;
  static const unlockScale = 0.94;
  static const unlockLiftPx = 12.0;
  static const shakePx = 10.0;
  static const emptyFloatPx = 4.0;
  static const pageScaleBack = 0.96;
  static const checkboxScale = 0.92;
  static const selectEnterScale = 0.94;
  static const pageSlide = 0.14;
  static const pageParallax = 0.06;
  static const tabSlide = 0.02;
  static const tabSlidePx = 8.0;
  static const listSlidePx = 14.0;
  static const barSlide = 0.18;
  static const listStaggerCount = 8;
}

/// Status colours that sit beside [ColorScheme].
class KvStatus extends ThemeExtension<KvStatus> {
  const KvStatus({
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.success,
    required this.info,
    required this.track,
  });

  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color success;
  final Color info;
  final Color track;

  static const dark = KvStatus(
    warning: Color(0xFFF2C14E),
    warningContainer: Color(0xFF30260F),
    onWarningContainer: Color(0xFFFFE6A8),
    success: Color(0xFF7AD69B),
    info: Color(0xFFA8C7FA),
    track: Color(0xFF7A7A7A),
  );

  static const light = KvStatus(
    warning: Color(0xFF8A5A00),
    warningContainer: Color(0xFFFFEFC7),
    onWarningContainer: Color(0xFF2A1C00),
    success: Color(0xFF1B7A43),
    info: Color(0xFF2457C5),
    track: Color(0xFF7E8189),
  );

  static KvStatus of(BuildContext context) {
    return Theme.of(context).extension<KvStatus>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  KvStatus copyWith({
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? success,
    Color? info,
    Color? track,
  }) {
    return KvStatus(
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      success: success ?? this.success,
      info: info ?? this.info,
      track: track ?? this.track,
    );
  }

  @override
  KvStatus lerp(ThemeExtension<KvStatus>? other, double t) {
    if (other is! KvStatus) {
      return this;
    }
    return KvStatus(
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      success: Color.lerp(success, other.success, t)!,
      info: Color.lerp(info, other.info, t)!,
      track: Color.lerp(track, other.track, t)!,
    );
  }
}

TextTheme kvTextTheme(Color onSurface, Color onSurfaceVariant) {
  TextStyle sans({
    required double size,
    required FontWeight weight,
    required double height,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: 'KeyvaultSans',
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: 0,
      color: color ?? onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  return TextTheme(
    headlineMedium: sans(size: 28, weight: FontWeight.w600, height: 1.2857),
    headlineSmall: sans(size: 24, weight: FontWeight.w600, height: 1.3333),
    titleLarge: sans(size: 22, weight: FontWeight.w600, height: 1.2727),
    titleMedium: sans(size: 16, weight: FontWeight.w600, height: 1.5),
    titleSmall: sans(size: 14, weight: FontWeight.w600, height: 1.4286),
    bodyLarge: sans(size: 16, weight: FontWeight.w400, height: 1.5),
    bodyMedium: sans(size: 14, weight: FontWeight.w400, height: 1.4286),
    bodySmall: sans(
      size: 12,
      weight: FontWeight.w400,
      height: 1.3333,
      color: onSurfaceVariant,
    ),
    labelLarge: sans(size: 14, weight: FontWeight.w600, height: 1.4286),
    labelMedium: sans(size: 12, weight: FontWeight.w600, height: 1.3333),
    labelSmall: sans(size: 12, weight: FontWeight.w600, height: 1.3333),
  );
}

TextStyle kvMono(BuildContext context, {double size = 16, FontWeight? weight}) {
  return TextStyle(
    fontFamily: 'KeyvaultMono',
    fontSize: size,
    fontWeight: weight ?? FontWeight.w400,
    height: size >= 24 ? 1.3333 : 1.5,
    letterSpacing: 0,
    color: Theme.of(context).colorScheme.onSurface,
  );
}

ColorScheme kvColorScheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  if (dark) {
    return const ColorScheme.dark(
      primary: KvColors.darkPrimary,
      onPrimary: KvColors.darkOnPrimary,
      secondary: KvColors.darkOnSurfaceVariant,
      onSecondary: KvColors.darkOnPrimary,
      secondaryContainer: KvColors.darkSecondaryContainer,
      onSecondaryContainer: KvColors.darkOnSecondaryContainer,
      tertiary: KvColors.darkOnSurfaceVariant,
      onTertiary: KvColors.darkOnPrimary,
      tertiaryContainer: KvColors.darkSurfaceHighest,
      onTertiaryContainer: KvColors.darkOnSurface,
      error: KvColors.darkError,
      onError: KvColors.darkOnPrimary,
      errorContainer: KvColors.darkErrorContainer,
      onErrorContainer: KvColors.darkOnErrorContainer,
      surface: KvColors.darkSurface,
      onSurface: KvColors.darkOnSurface,
      onSurfaceVariant: KvColors.darkOnSurfaceVariant,
      outline: KvColors.darkOutline,
      outlineVariant: KvColors.darkOutlineVariant,
      inverseSurface: KvColors.darkOnSurface,
      onInverseSurface: KvColors.darkSurface,
      surfaceTint: Colors.transparent,
      surfaceContainerHighest: KvColors.darkSurfaceHighest,
      surfaceContainerHigh: KvColors.darkSurfaceHigh,
      surfaceContainer: Color(0xFF121212),
      surfaceContainerLow: Color(0xFF0A0A0A),
      surfaceContainerLowest: KvColors.darkSurface,
    );
  }
  return const ColorScheme.light(
    primary: KvColors.lightPrimary,
    onPrimary: KvColors.lightOnPrimary,
    secondary: KvColors.lightOnSurfaceVariant,
    onSecondary: KvColors.lightOnPrimary,
    secondaryContainer: KvColors.lightSecondaryContainer,
    onSecondaryContainer: KvColors.lightOnSecondaryContainer,
    tertiary: KvColors.lightOnSurfaceVariant,
    onTertiary: KvColors.lightOnPrimary,
    tertiaryContainer: KvColors.lightSurfaceHighest,
    onTertiaryContainer: KvColors.lightOnSurface,
    error: KvColors.lightError,
    onError: KvColors.lightOnPrimary,
    errorContainer: KvColors.lightErrorContainer,
    onErrorContainer: KvColors.lightOnErrorContainer,
    surface: KvColors.lightSurface,
    onSurface: KvColors.lightOnSurface,
    onSurfaceVariant: KvColors.lightOnSurfaceVariant,
    outline: KvColors.lightOutline,
    outlineVariant: KvColors.lightOutlineVariant,
    inverseSurface: KvColors.lightOnSurface,
    onInverseSurface: KvColors.lightOnPrimary,
    surfaceTint: Colors.transparent,
    surfaceContainerHighest: KvColors.lightSurfaceHighest,
    surfaceContainerHigh: KvColors.lightSurfaceHigh,
    surfaceContainer: KvColors.lightSurfaceHigh,
    surfaceContainerLow: KvColors.lightSurface,
    surfaceContainerLowest: KvColors.lightSurfaceHigh,
  );
}

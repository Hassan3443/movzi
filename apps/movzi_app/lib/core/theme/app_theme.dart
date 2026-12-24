import 'package:movzi_app/core/material.dart';

import 'tokens.dart';

/// Builds the one MOVZI theme, with two density/contrast variants.
///
/// `AppTheme.shipper()` is the default look. `AppTheme.driver()` raises the
/// type scale, the minimum touch target and the contrast of secondary text,
/// because a driver reads this on a cheap Android phone in direct sun with
/// one thumb.
abstract final class AppTheme {
  /// [family] picks the bundled face; it is the one switch the type comparison
  /// needs, and every caller that omits it gets the app's chosen face.
  static ThemeData shipper({String? family}) => _build(
        family: family,
        textTheme: AppTypography.shipper(family: family),
        minTouch: AppSpacing.touchMin,
        screenPadding: AppSpacing.screen,
        mutedText: AppColors.inkMuted,
      );

  static ThemeData driver({String? family}) => _build(
        family: family,
        textTheme: AppTypography.driver(family: family),
        minTouch: AppSpacing.driverTouch,
        screenPadding: AppSpacing.driverScreen,
        mutedText: AppColors.greenMid,
      );

  static ThemeData _build({
    String? family,
    required TextTheme textTheme,
    required double minTouch,
    required double screenPadding,
    required Color mutedText,
  }) {
    const ColorScheme scheme = ColorScheme.light(
      primary: AppColors.deepGreen,
      onPrimary: AppColors.onDark,
      primaryContainer: AppColors.greenTint,
      onPrimaryContainer: AppColors.deepGreen,
      // Secondary is not lime. Lime is the one action on a screen, and the
      // scheme's secondary colours leak into chips, switches and dividers, so it
      // points at ink instead.
      secondary: AppColors.ink,
      onSecondary: AppColors.onDark,
      secondaryContainer: AppColors.limeTint,
      onSecondaryContainer: AppColors.deepGreen,
      error: AppColors.danger,
      onError: AppColors.onDark,
      errorContainer: AppColors.dangerTint,
      onErrorContainer: AppColors.danger,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      outline: AppColors.outline,
      shadow: Color(0x1A0B3D2E),
    );

    final TextTheme themed = textTheme.copyWith(
      bodyMedium: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
      bodySmall: textTheme.bodySmall?.copyWith(color: mutedText),
    );

    return ThemeData(
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        for (final platform in TargetPlatform.values) platform: const _MoveTransition(),
      }),
      highlightColor: AppColors.ink.withAlpha(20),
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.offWhite,
      // The family on the theme, not only on the styles above: a widget that
      // asks Material for a text style we do not define still has to come back
      // in Tajawal, or Android fills the gap with Roboto and one screen ends up
      // in a different face from the one next to it.
      fontFamily: family ?? AppTypography.family,
      textTheme: themed,
      visualDensity: VisualDensity.standard,
      // Padded, not the platform default: on web and desktop Material shrinks
      // chips and other compact controls to their visual box, which measured 40
      // tall for the category chips and 38 for the header pill. A thumb needs
      // 48 whatever the app is running on.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.offWhite,
        foregroundColor: AppColors.ink,
        elevation: AppElevation.flat,
        titleSpacing: screenPadding,
        scrolledUnderElevation: AppElevation.flat,
        centerTitle: false,
        titleTextStyle: themed.titleLarge?.copyWith(color: AppColors.deepGreen),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: AppElevation.control,
          shadowColor: AppElevation.shadow,
          surfaceTintColor: Colors.transparent,
          backgroundColor: AppColors.deepGreen,
          foregroundColor: AppColors.onDark,
          disabledBackgroundColor: AppColors.divider,
          disabledForegroundColor: AppColors.inkMuted,
          minimumSize: Size.fromHeight(minTouch + 8),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: themed.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: AppElevation.control,
          shadowColor: AppElevation.shadow,
          surfaceTintColor: Colors.transparent,
          minimumSize: Size(minTouch, minTouch),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.deepGreen,
          minimumSize: Size.fromHeight(minTouch),
          side: const BorderSide(color: AppColors.deepGreen, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: themed.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.deepGreen,
          minimumSize: Size(minTouch, minTouch),
          textStyle: themed.labelLarge,
        ),
      ),
      iconButtonTheme:
          IconButtonThemeData(style: IconButton.styleFrom(minimumSize: Size.square(minTouch))),
      inputDecorationTheme: InputDecorationTheme(
        errorMaxLines: 3,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        hintStyle: themed.bodyMedium?.copyWith(color: AppColors.inkMuted),
        labelStyle: themed.bodyMedium?.copyWith(color: mutedText),
        errorStyle: themed.bodySmall?.copyWith(color: AppColors.danger),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.outline, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.outline, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.deepGreen, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.limeTint,
        side: const BorderSide(color: AppColors.outline, width: 1.2),
        labelStyle: themed.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.deepGreen,
        contentTextStyle: themed.bodyMedium?.copyWith(color: AppColors.onDark),
        actionTextColor: AppColors.onDark,
        behavior: SnackBarBehavior.floating,
        // The bottom bar is the shell's own widget, not the Scaffold's
        // bottomNavigationBar, so a floating snack bar lands on top of it and
        // hides the tabs the person is about to use. The inset lifts every toast
        // clear of the bar, once, for the whole app.
        insetPadding: const EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.navBarHeight + AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.deepGreen,
        linearMinHeight: 3,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        elevation: AppElevation.overlay,
        backgroundColor: AppColors.offWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
        ),
      ),
      // Kept as a theme extension so any screen can read the screen padding
      // without importing a constant twice.
      extensions: <ThemeExtension<dynamic>>[
        MovziLayout(screenPadding: screenPadding, touch: minTouch),
      ],
    );
  }
}

/// Carries layout numbers that depend on which app is running, so shared
/// widgets read them from the theme instead of branching on role.
@immutable
class MovziLayout extends ThemeExtension<MovziLayout> {
  const MovziLayout({required this.screenPadding, required this.touch});

  final double screenPadding;
  final double touch;

  @override
  MovziLayout copyWith({double? screenPadding}) {
    return MovziLayout(screenPadding: screenPadding ?? this.screenPadding, touch: touch);
  }

  @override
  MovziLayout lerp(ThemeExtension<MovziLayout>? other, double t) {
    if (other is! MovziLayout) {
      return this;
    }
    return MovziLayout(
      touch: touch + (other.touch - touch) * t,
      screenPadding: screenPadding + (other.screenPadding - screenPadding) * t,
    );
  }
}

class _MoveTransition extends PageTransitionsBuilder {
  const _MoveTransition();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final progress = animation.drive(CurveTween(curve: AppMotion.curve));
    return FadeTransition(
        opacity: progress,
        child: SlideTransition(
            position: Tween(begin: const Offset(0, .045), end: Offset.zero).animate(progress),
            child: child));
  }
}

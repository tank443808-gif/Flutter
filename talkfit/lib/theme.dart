import 'package:flutter/material.dart';

/// TalkFit 브랜드 컬러 (디자인 가이드 2장)
class TalkColors {
  TalkColors._();

  static const primary = Color(0xFF3985E8); // 주요 버튼, 링크, 핵심 메뉴
  static const accent = Color(0xFF8065E8); // AI 기능, 강조 요소
  static const background = Color(0xFFF5F7FC);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF202B40);
  static const textSecondary = Color(0xFF718096);
  static const success = Color(0xFF20B486);
  static const warning = Color(0xFFF5A623);
  static const border = Color(0xFFE7EBF3);
  static const danger = Color(0xFFE5574F);

  static const primarySoft = Color(0xFFEAF2FD);
  static const accentSoft = Color(0xFFF0EDFD);
  static const successSoft = Color(0xFFE6F7F1);
  static const warningSoft = Color(0xFFFEF4E4);

  /// 블루 → 퍼플 (제한적으로 사용)
  static const gradient = LinearGradient(
    colors: [primary, accent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// 매우 약한 카드 그림자
  static const shadow = [BoxShadow(color: Color(0x0A202B40), blurRadius: 16, offset: Offset(0, 4))];
}

/// 디자인 토큰
class TalkRadius {
  TalkRadius._();
  static const card = 16.0; // 12~18
  static const button = 12.0; // 10~14
}

ThemeData buildTalkTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: TalkColors.primary, brightness: Brightness.light).copyWith(
    primary: TalkColors.primary,
    onPrimary: Colors.white,
    primaryContainer: TalkColors.primarySoft,
    onPrimaryContainer: TalkColors.primary,
    secondary: TalkColors.accent,
    onSecondary: Colors.white,
    secondaryContainer: TalkColors.accentSoft,
    onSecondaryContainer: TalkColors.accent,
    tertiary: TalkColors.success,
    error: TalkColors.danger,
    surface: TalkColors.card,
    onSurface: TalkColors.text,
    onSurfaceVariant: TalkColors.textSecondary,
    outline: TalkColors.textSecondary,
    outlineVariant: TalkColors.border,
    surfaceContainerLowest: TalkColors.card,
    surfaceContainerLow: TalkColors.background,
    surfaceContainer: TalkColors.background,
    surfaceContainerHigh: const Color(0xFFEFF2F8),
  );

  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(TalkRadius.button));
  const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
  const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme
      .apply(bodyColor: TalkColors.text, displayColor: TalkColors.text)
      .copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: TalkColors.text),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: TalkColors.text),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: TalkColors.text),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: TalkColors.text),
        titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: TalkColors.text),
        bodySmall: base.textTheme.bodySmall?.copyWith(color: TalkColors.textSecondary, height: 1.45),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(color: TalkColors.text, height: 1.5),
        labelMedium: base.textTheme.labelMedium?.copyWith(color: TalkColors.textSecondary),
      );

  return base.copyWith(
    scaffoldBackgroundColor: TalkColors.background,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: TalkColors.card,
      foregroundColor: TalkColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 18),
      shape: const Border(bottom: BorderSide(color: TalkColors.border)),
    ),
    cardTheme: CardThemeData(
      color: TalkColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TalkRadius.card),
        side: const BorderSide(color: TalkColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: buttonShape,
        padding: buttonPadding,
        textStyle: buttonText,
        disabledBackgroundColor: TalkColors.border,
        disabledForegroundColor: TalkColors.textSecondary,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: buttonShape,
        padding: buttonPadding,
        textStyle: buttonText,
        foregroundColor: TalkColors.text,
        side: const BorderSide(color: TalkColors.border),
        backgroundColor: TalkColors.card,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: buttonShape,
        textStyle: buttonText.copyWith(fontSize: 14),
        foregroundColor: TalkColors.primary,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: TalkColors.textSecondary)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TalkColors.card,
      hintStyle: const TextStyle(color: TalkColors.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        borderSide: const BorderSide(color: TalkColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        borderSide: const BorderSide(color: TalkColors.border),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        borderSide: const BorderSide(color: TalkColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        borderSide: const BorderSide(color: TalkColors.primary, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: TalkColors.card,
      selectedColor: TalkColors.primarySoft,
      side: const BorderSide(color: TalkColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(color: TalkColors.text, fontSize: 13, fontWeight: FontWeight.w500),
      secondaryLabelStyle: const TextStyle(color: TalkColors.primary, fontWeight: FontWeight.w600),
      checkmarkColor: TalkColors.primary,
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(buttonShape),
        side: const WidgetStatePropertyAll(BorderSide(color: TalkColors.border)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? TalkColors.primarySoft : TalkColors.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? TalkColors.primary : TalkColors.text,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? TalkColors.primary : TalkColors.textSecondary,
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: TalkColors.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: TalkColors.primarySoft,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? TalkColors.primary : TalkColors.textSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? TalkColors.primary : TalkColors.textSecondary),
      ),
    ),
    dividerTheme: const DividerThemeData(color: TalkColors.border, space: 1, thickness: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: TalkColors.primary,
      linearTrackColor: TalkColors.border,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? TalkColors.primary : TalkColors.border,
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: TalkColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TalkRadius.card + 2)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: TalkColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        side: const BorderSide(color: TalkColors.border),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: TalkColors.text,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TalkRadius.button)),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: TalkColors.textSecondary,
      collapsedIconColor: TalkColors.textSecondary,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: TalkColors.text, borderRadius: BorderRadius.circular(8)),
    ),
  );
}

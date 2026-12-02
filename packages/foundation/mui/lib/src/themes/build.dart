import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mui/src/themes/color_scheme.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/mui_tokens.dart';
import 'package:mui/src/themes/page_transitions.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';
import 'package:swift_transitions/swift_transitions.dart'
    show SwiftPageTransitionsBuilder;

Widget _backIcon(BuildContext context) => const Icon(LucideIcons.arrowLeft);

Widget _closeIcon(BuildContext context) => const Icon(LucideIcons.x);

Widget _menuIcon(BuildContext context) => const Icon(LucideIcons.menu);

const ActionIconThemeData _actionIconTheme = ActionIconThemeData(
  backButtonIconBuilder: _backIcon,
  closeButtonIconBuilder: _closeIcon,
  drawerButtonIconBuilder: _menuIcon,
  endDrawerButtonIconBuilder: _menuIcon,
);

SystemUiOverlayStyle systemOverlayStyleOf(Brightness brightness) {
  final icons = brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: brightness,
    statusBarIconBrightness: icons,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData buildMuiTheme({
  required Brightness brightness,
  MuiAccent accent = const MuiAccent.neutral(),
  MuiFontConfig font = const MuiFontConfig(),
  MuiRadii radii = const MuiRadii(),
  MuiDensity density = const MuiDensity.touch(),
  MuiSpacing spacing = const MuiSpacing(),
  MuiMotion motion = const MuiMotion(),
  MuiBorders borders = const MuiBorders(),
  MuiElevations? elevations,
  MuiStateTokens states = const MuiStateTokens(),
  Color onMedia = const Color(0xFFFFFFFF),
  double contrastLevel = 0,
}) {
  final roles = resolveColorRoles(
    brightness,
    accent,
    contrastLevel: contrastLevel,
  );
  final cs = roles.scheme;
  final text = buildTextTheme(font, cs.onSurface);

  final tokens = MuiTokens(
    onMedia: onMedia,
    dim: roles.dim,
    success: roles.status[MuiStatus.success]!,
    info: roles.status[MuiStatus.info]!,
    warning: roles.status[MuiStatus.warning]!,
    font: font,
    radii: radii,
    density: density,
    spacing: spacing,
    motion: motion,
    borders: borders,
    elevations: elevations ?? MuiElevations.of(brightness),
    states: states,
  );

  final pageTransitions = MuiPageTransitionsBuilder(
    motion: motion,
    scrim: cs.scrim,
    radius: radii.md,
  );

  final pointer = density.mode == MuiInputMode.pointer;
  final fieldRadius = BorderRadius.circular(
    MuiRadius.forHeight(density.fieldMin),
  );
  final lgRadius = BorderRadius.circular(radii.lg);
  final groupRadius = BorderRadius.circular(tokens.containerRadius(.group));
  final modalRadius = BorderRadius.circular(tokens.containerRadius(.modal));

  final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(density.controlRadius),
    ),
  );
  final buttonStyle = ButtonStyle(
    shape: buttonShape,
    minimumSize: pointer
        ? WidgetStatePropertyAll(Size(0, density.controlMd))
        : null,
    padding: pointer
        ? const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12))
        : null,
    visualDensity: pointer ? VisualDensity.standard : null,
    tapTargetSize: pointer ? MaterialTapTargetSize.shrinkWrap : null,
  );

  InputBorder fieldBorder(Color color, double width) => OutlineInputBorder(
    borderRadius: fieldRadius,
    borderSide: color == Colors.transparent
        ? BorderSide.none
        : BorderSide(color: color, width: width),
  );

  return ThemeData(
    colorScheme: cs,
    brightness: brightness,
    fontFamily: font.family,
    typography: Typography.material2021(
      platform: defaultTargetPlatform,
      colorScheme: cs,
    ),
    textTheme: text,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    actionIconTheme: _actionIconTheme,
    extensions: [tokens],

    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        TargetPlatform.android: pageTransitions,
        TargetPlatform.iOS: const SwiftPageTransitionsBuilder(),
        TargetPlatform.macOS: const MuiDesktopPageTransitionsBuilder(),
        TargetPlatform.windows: const MuiDesktopPageTransitionsBuilder(),
        TargetPlatform.linux: const MuiDesktopPageTransitionsBuilder(),
      },
    ),

    iconTheme: IconThemeData(color: cs.onSurface),
    primaryIconTheme: IconThemeData(color: cs.onPrimary),
    dividerColor: cs.outlineVariant,
    hintColor: cs.onSurfaceVariant,
    unselectedWidgetColor: cs.onSurfaceVariant,
    disabledColor: cs.onSurface.withValues(alpha: states.disabledOpacity),
    shadowColor: cs.shadow,

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: cs.primary,
      selectionColor: cs.primary.withValues(alpha: 0.25),
      selectionHandleColor: cs.primary,
    ),

    splashFactory: NoSplash.splashFactory,
    highlightColor: cs.onSurface.withValues(alpha: states.pressedOpacity),
    hoverColor: cs.onSurface.withValues(alpha: states.hoverOpacity),
    focusColor: cs.onSurface.withValues(alpha: states.focusOpacity),

    cardTheme: CardThemeData(
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: groupRadius),
    ),

    filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
    textButtonTheme: TextButtonThemeData(style: buttonStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: buttonStyle.copyWith(elevation: const WidgetStatePropertyAll(0)),
    ),
    iconButtonTheme: IconButtonThemeData(style: buttonStyle),

    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const Icon(LucideIcons.check),
      style: buttonStyle,
    ),

    chipTheme: ChipThemeData(
      // 设了 color 后 RawChip 不再画悬停层，交互态只能在这里叠；用 fromMap 保住 ThemeData 的值相等。
      color: WidgetStateProperty.fromMap({
        WidgetState.disabled: cs.onSurface.withValues(
          alpha: states.disabledContainerOpacity,
        ),
        WidgetState.selected &
            (WidgetState.pressed | WidgetState.focused): Color.alphaBlend(
          cs.onSecondaryContainer.withValues(alpha: states.pressedOpacity),
          cs.secondaryContainer,
        ),
        WidgetState.selected & WidgetState.hovered: Color.alphaBlend(
          cs.onSecondaryContainer.withValues(alpha: states.hoverOpacity),
          cs.secondaryContainer,
        ),
        WidgetState.selected: cs.secondaryContainer,
        WidgetState.pressed | WidgetState.focused: Color.alphaBlend(
          cs.onSurfaceVariant.withValues(alpha: states.pressedOpacity),
          cs.surfaceContainerHighest,
        ),
        WidgetState.hovered: Color.alphaBlend(
          cs.onSurfaceVariant.withValues(alpha: states.hoverOpacity),
          cs.surfaceContainerHighest,
        ),
        WidgetState.any: cs.surfaceContainerHighest,
      }),
      labelStyle: text.labelLarge?.copyWith(
        color: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return cs.onSurface;
          return states.contains(WidgetState.selected)
              ? cs.onSecondaryContainer
              : cs.onSurfaceVariant;
        }),
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      checkmarkColor: cs.onSecondaryContainer,
      elevation: 0,
      pressElevation: 0,
    ),

    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      isDense: true,
      fillColor: cs.surfaceContainerHighest,
      contentPadding: pointer
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      border: fieldBorder(Colors.transparent, 0),
      enabledBorder: fieldBorder(Colors.transparent, 0),
      disabledBorder: fieldBorder(Colors.transparent, 0),
      focusedBorder: fieldBorder(cs.primary, borders.ring),
      errorBorder: fieldBorder(cs.error, borders.thin),
      focusedErrorBorder: fieldBorder(cs.error, borders.ring),
    ),

    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: cs.surface,
      scrolledUnderElevation: 0,
      systemOverlayStyle: systemOverlayStyleOf(brightness),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.24),
      elevation: 8,
      barrierColor: cs.scrim.withValues(alpha: 0.32),
      shape: RoundedRectangleBorder(borderRadius: modalRadius),
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: cs.onSurface,
      ),
      contentTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surfaceContainer,
      modalBackgroundColor: cs.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: modalRadius.topLeft),
      ),
    ),

    menuTheme: MenuThemeData(
      style: MenuStyle(
        elevation: WidgetStateProperty.all(0),
        surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
        backgroundColor: WidgetStatePropertyAll(cs.surfaceContainer),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: groupRadius,
            side: BorderSide(color: cs.outlineVariant, width: borders.hairline),
          ),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: cs.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: groupRadius),
    ),

    datePickerTheme: DatePickerThemeData(
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: modalRadius),
    ),
    timePickerTheme: TimePickerThemeData(
      shape: RoundedRectangleBorder(borderRadius: modalRadius),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: WidgetStateProperty.all(0),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: MuiRadius.sm),
      ),
    ),
    searchViewTheme: SearchViewThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: lgRadius),
    ),

    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: cs.inverseSurface,
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(28)),
        boxShadow: pointer ? tokens.elevations.high : null,
      ),
      textStyle: text.bodySmall?.copyWith(
        color: cs.onInverseSurface,
        fontSize: pointer ? 12 : null,
        height: pointer ? 16 / 12 : null,
      ),
    ),

    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(cs.secondary.withValues(alpha: 0.4)),
      thickness: WidgetStatePropertyAll(density.scrollbarThickness),
      radius: const Radius.circular(2.0),
      mainAxisMargin: 24.0,
    ),
  );
}

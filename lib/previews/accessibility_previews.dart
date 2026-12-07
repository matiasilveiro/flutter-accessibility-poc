import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

/// Theme configuration for widget previews matching the app's Material 3 setup
/// and supporting high-contrast variants and runtime brightness toggling.
final class AppPreviewThemeData extends PreviewThemeData {
  const AppPreviewThemeData({this.highContrast = false});

  final bool highContrast;

  @override
  Widget apply(BuildContext context, Widget child) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;

    final ColorScheme colorScheme = switch ((highContrast, isDark)) {
      (true, false) => const ColorScheme.highContrastLight(),
      (true, true) => const ColorScheme.highContrastDark(),
      (false, false) => ColorScheme.fromSeed(
        seedColor: Colors.deepPurple,
        brightness: Brightness.light,
      ),
      (false, true) => ColorScheme.fromSeed(
        seedColor: Colors.deepPurple,
        brightness: Brightness.dark,
      ),
    };

    return Theme(
      data: ThemeData(
        colorScheme: colorScheme,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        useMaterial3: true,
      ),
      child: child,
    );
  }
}

/// Color vision deficiency simulation modes for [colorBlindnessWrapper].
enum ColorBlindnessMode {
  protanopia,
  deuteranopia,
  tritanopia,
  grayscale;

  /// Standard 4x5 color filter matrix simulating this color vision mode.
  List<double> get matrix => switch (this) {
    ColorBlindnessMode.protanopia => const <double>[
      0.567, 0.433, 0.0, 0.0, 0.0,
      0.558, 0.442, 0.0, 0.0, 0.0,
      0.0, 0.242, 0.758, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ],
    ColorBlindnessMode.deuteranopia => const <double>[
      0.625, 0.375, 0.0, 0.0, 0.0,
      0.70, 0.30, 0.0, 0.0, 0.0,
      0.0, 0.30, 0.70, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ],
    ColorBlindnessMode.tritanopia => const <double>[
      0.95, 0.05, 0.0, 0.0, 0.0,
      0.0, 0.433, 0.567, 0.0, 0.0,
      0.0, 0.475, 0.525, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ],
    ColorBlindnessMode.grayscale => const <double>[
      0.2126, 0.7152, 0.0722, 0.0, 0.0,
      0.2126, 0.7152, 0.0722, 0.0, 0.0,
      0.2126, 0.7152, 0.0722, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ],
  };
}

/// Wraps [child] with accessibility [MediaQueryData] overrides while preserving
/// outer `size`, `textScaler`, and `platformBrightness` from the previewer.
Widget accessibilityMediaQueryWrapper(
  Widget child, {
  bool? boldText,
  bool? highContrast,
  bool? disableAnimations,
  bool? invertColors,
  bool? accessibleNavigation,
  bool? onOffSwitchLabels,
  TextDirection? textDirection,
}) {
  return Builder(
    builder: (context) {
      final data = MediaQuery.of(context).copyWith(
        boldText: boldText,
        highContrast: highContrast,
        disableAnimations: disableAnimations,
        invertColors: invertColors,
        accessibleNavigation: accessibleNavigation,
        onOffSwitchLabels: onOffSwitchLabels,
      );

      Widget result = MediaQuery(
        data: data,
        child: child,
      );

      if (textDirection != null) {
        result = Directionality(
          textDirection: textDirection,
          child: result,
        );
      }

      return result;
    },
  );
}

/// Public preview wrapper that enables bold text and high contrast flags.
Widget boldHighContrastWrapper(Widget child) => accessibilityMediaQueryWrapper(
  child,
  boldText: true,
  highContrast: true,
);

/// Public preview wrapper that forces right-to-left text directionality.
Widget rtlWrapper(Widget child) => accessibilityMediaQueryWrapper(
  child,
  textDirection: TextDirection.rtl,
);

/// Wraps [child] with a [ColorFiltered] simulating [mode].
Widget colorBlindnessWrapper(Widget child, ColorBlindnessMode mode) =>
    ColorFiltered(
      colorFilter: ColorFilter.matrix(mode.matrix),
      child: child,
    );

/// Public preview wrapper simulating deuteranopia (red-green color blindness).
Widget deuteranopiaWrapper(Widget child) =>
    colorBlindnessWrapper(child, ColorBlindnessMode.deuteranopia);

/// Public preview wrapper simulating grayscale / achromatopsia.
Widget grayscaleWrapper(Widget child) =>
    colorBlindnessWrapper(child, ColorBlindnessMode.grayscale);

/// Reusable [MultiPreview] generating a matrix of accessibility previews
/// (text scaling, bold + high contrast, dark mode, and optional color blindness / RTL).
final class AccessibilityPreviews extends MultiPreview {
  const AccessibilityPreviews({
    this.group = 'Accessibility',
    this.size = const Size(390, 640),
    this.includeColorBlindness = false,
    this.includeRtl = false,
  });

  final String group;
  final Size size;
  final bool includeColorBlindness;
  final bool includeRtl;

  static PreviewThemeData _defaultTheme() => const AppPreviewThemeData();

  static PreviewThemeData _highContrastTheme() =>
      const AppPreviewThemeData(highContrast: true);

  @override
  List<Preview> get previews => <Preview>[
    Preview(
      group: group,
      name: 'Default (1.0x)',
      size: size,
      brightness: Brightness.light,
      theme: _defaultTheme,
    ),
    Preview(
      group: group,
      name: 'Large text (1.5x)',
      size: size,
      textScaleFactor: 1.5,
      brightness: Brightness.light,
      theme: _defaultTheme,
    ),
    Preview(
      group: group,
      name: 'Max text (2.0x)',
      size: size,
      textScaleFactor: 2.0,
      brightness: Brightness.light,
      theme: _defaultTheme,
    ),
    Preview(
      group: group,
      name: 'Bold + High Contrast',
      size: size,
      brightness: Brightness.light,
      theme: _highContrastTheme,
      wrapper: boldHighContrastWrapper,
    ),
    Preview(
      group: group,
      name: 'Dark + Large text (1.5x)',
      size: size,
      textScaleFactor: 1.5,
      brightness: Brightness.dark,
      theme: _defaultTheme,
    ),
    if (includeColorBlindness)
      Preview(
        group: group,
        name: 'Deuteranopia (color blindness)',
        size: size,
        brightness: Brightness.light,
        theme: _defaultTheme,
        wrapper: deuteranopiaWrapper,
      ),
    if (includeRtl)
      Preview(
        group: group,
        name: 'RTL',
        size: size,
        brightness: Brightness.light,
        theme: _defaultTheme,
        wrapper: rtlWrapper,
      ),
  ];
}

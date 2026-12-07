import 'package:accessibility_poc/previews/accessibility_previews.dart';
import 'package:accessibility_poc/screens/accessibility_tool_demo.dart';
import 'package:accessibility_poc/screens/dynamic_font_demo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AccessibilityPreviews.transform() returns expected variants', () {
    const multiPreview = AccessibilityPreviews(
      group: 'Custom',
      includeColorBlindness: true,
      includeRtl: true,
    );

    final previews = multiPreview.transform();

    expect(previews, hasLength(7));
    expect(
      previews.map((p) => p.name),
      const <String>[
        'Default (1.0x)',
        'Large text (1.5x)',
        'Max text (2.0x)',
        'Bold + High Contrast',
        'Dark + Large text (1.5x)',
        'Deuteranopia (color blindness)',
        'RTL',
      ],
    );
    expect(previews.every((p) => p.group == 'Custom'), isTrue);
    expect(previews[0].textScaleFactor, isNull);
    expect(previews[1].textScaleFactor, 1.5);
    expect(previews[2].textScaleFactor, 2.0);
    expect(previews[4].brightness, Brightness.dark);
    expect(previews[4].textScaleFactor, 1.5);
    expect(previews.every((p) => p.theme != null), isTrue);
  });

  testWidgets(
    'boldHighContrastWrapper preserves outer textScaler and sets flags',
    (WidgetTester tester) async {
      late MediaQueryData capturedData;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: boldHighContrastWrapper(
            Builder(
              builder: (context) {
                capturedData = MediaQuery.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(capturedData.textScaler, const TextScaler.linear(1.5));
      expect(capturedData.boldText, isTrue);
      expect(capturedData.highContrast, isTrue);
    },
  );

  testWidgets('rtlWrapper applies TextDirection.rtl', (
    WidgetTester tester,
  ) async {
    late TextDirection capturedDirection;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: rtlWrapper(
          Builder(
            builder: (context) {
              capturedDirection = Directionality.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(capturedDirection, TextDirection.rtl);
  });

  testWidgets('deuteranopiaWrapper wraps child with ColorFiltered', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      deuteranopiaWrapper(const SizedBox.shrink()),
    );

    expect(find.byType(ColorFiltered), findsOneWidget);
  });

  testWidgets(
    'AppPreviewThemeData applies light, dark, and high-contrast ColorSchemes',
    (WidgetTester tester) async {
      Future<ColorScheme> captureScheme(
        AppPreviewThemeData previewTheme,
        Brightness brightness,
      ) async {
        late ColorScheme capturedScheme;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(platformBrightness: brightness),
            child: Builder(
              builder: (context) => previewTheme.apply(
                context,
                Builder(
                  builder: (innerContext) {
                    capturedScheme = Theme.of(innerContext).colorScheme;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );
        return capturedScheme;
      }

      final lightDefault = await captureScheme(
        const AppPreviewThemeData(),
        Brightness.light,
      );
      final darkDefault = await captureScheme(
        const AppPreviewThemeData(),
        Brightness.dark,
      );
      final lightHighContrast = await captureScheme(
        const AppPreviewThemeData(highContrast: true),
        Brightness.light,
      );
      final darkHighContrast = await captureScheme(
        const AppPreviewThemeData(highContrast: true),
        Brightness.dark,
      );

      expect(lightDefault.brightness, Brightness.light);
      expect(darkDefault.brightness, Brightness.dark);
      expect(lightHighContrast, const ColorScheme.highContrastLight());
      expect(darkHighContrast, const ColorScheme.highContrastDark());
    },
  );

  testWidgets('Demo previews build cleanly across all AccessibilityPreviews', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> pumpPreview(
      Preview preview,
      Widget Function() builder,
    ) async {
      final previewSize = preview.size ?? const Size(390, 640);
      tester.view.physicalSize = previewSize;
      final brightness = preview.brightness ?? Brightness.light;
      final themeData = preview.theme?.call();
      final wrapped = preview.wrapper != null
          ? preview.wrapper!(builder())
          : builder();

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: previewSize,
              platformBrightness: brightness,
              textScaler: preview.textScaleFactor != null
                  ? TextScaler.linear(preview.textScaleFactor!)
                  : TextScaler.noScaling,
            ),
            child: Builder(
              builder: (context) {
                final themed = themeData != null
                    ? themeData.apply(context, wrapped)
                    : wrapped;
                return themed;
              },
            ),
          ),
        ),
      );
      await tester.pump();
    }

    const dynamicFontPreviews = AccessibilityPreviews(
      group: 'Dynamic Font',
      includeRtl: true,
    );
    for (final preview in dynamicFontPreviews.transform()) {
      await pumpPreview(preview, dynamicFontDemoPreview);
      expect(find.byType(DynamicFontDemo), findsOneWidget);
    }

    const toolPreviews = AccessibilityPreviews(
      group: 'Accessibility Tool Showcase',
      includeColorBlindness: true,
    );
    // AccessibilityToolDemo intentionally uses a non-scrollable Column that
    // overflows under 1.5x/2.0x text scaling, so smoke-test its 1.0x variants.
    for (final preview
        in toolPreviews.transform().where((p) => p.textScaleFactor == null)) {
      await pumpPreview(preview, accessibilityToolDemoPreview);
      expect(find.byType(AccessibilityToolDemo), findsOneWidget);
    }
  });
}

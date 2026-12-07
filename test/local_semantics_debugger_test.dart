import 'package:accessibility_poc/previews/local_semantics_debugger.dart';
import 'package:accessibility_poc/screens/exclude_semantics_demo.dart';
import 'package:accessibility_poc/screens/merge_semantics_demo.dart';
import 'package:accessibility_poc/screens/semantics_hierarchy_demo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode _findBoundaryNode(WidgetTester tester) {
  final boundaryFinder = find.descendant(
    of: find.byType(LocalSemanticsDebugger),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Semantics && widget.container && widget.explicitChildNodes,
    ),
  );
  expect(boundaryFinder, findsOneWidget);
  final RenderObject renderObject = tester.renderObject(boundaryFinder);
  final SemanticsNode? boundaryNode = renderObject.debugSemantics;
  expect(boundaryNode, isNotNull);
  return boundaryNode!;
}

void main() {
  test('SemanticsPreviews.transform() returns Visual and Semantics Overlay', () {
    const multiPreview = SemanticsPreviews(group: 'Custom Semantics');
    final previews = multiPreview.transform();

    expect(previews, hasLength(2));
    expect(previews[0].name, 'Visual');
    expect(previews[0].group, 'Custom Semantics');
    expect(previews[0].wrapper, isNull);
    expect(previews[1].name, 'Semantics Overlay');
    expect(previews[1].group, 'Custom Semantics');
    expect(previews[1].wrapper, localSemanticsWrapper);
  });

  testWidgets(
    'LocalSemanticsDebugger isolates subtree semantics from outside siblings',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              const Text('Outside sibling'),
              LocalSemanticsDebugger(
                child: Semantics(
                  label: 'Inside only',
                  child: const SizedBox(width: 100, height: 40),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final boundaryNode = _findBoundaryNode(tester);
      final messages = collectLocalSemanticsMessages(boundaryNode);

      expect(messages, contains('Inside only'));
      expect(messages, isNot(contains('Outside sibling')));
    },
  );

  testWidgets(
    'LocalSemanticsDebugger renders and collects semantics for demo screens',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 640);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: LocalSemanticsDebugger(
            child: ExcludeSemanticsDemo(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final excludeMessages = collectLocalSemanticsMessages(
        _findBoundaryNode(tester),
      );
      expect(excludeMessages, contains('Transaction of 800.0 on 12/12/2020'));

      await tester.pumpWidget(
        const MaterialApp(
          home: LocalSemanticsDebugger(
            child: MergeSemanticsDemo(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final mergeMessages = collectLocalSemanticsMessages(
        _findBoundaryNode(tester),
      );
      expect(
        mergeMessages.any((m) => m.contains('Gift') && m.contains('800.0')),
        isTrue,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: LocalSemanticsDebugger(
            child: SemanticsHierarchyDemo(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final hierarchyMessages = collectLocalSemanticsMessages(
        _findBoundaryNode(tester),
      );
      expect(hierarchyMessages, contains('Say a message out loud (button)'));
    },
  );
}

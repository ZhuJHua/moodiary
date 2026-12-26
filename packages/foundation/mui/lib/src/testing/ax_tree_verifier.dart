import 'dart:typed_data';
import 'dart:ui' as ui;

typedef RecordedSemanticsNode = ({
  int id,
  int traversalParent,
  String label,
  String tooltip,
  List<int> childrenInTraversalOrder,
});

/// Replays Flutter's serialized semantics batches against the invariants
/// enforced by Chromium's `ui::AXTree::Unserialize` on Windows.
class AxTreeVerifier {
  final _children = <int, List<int>>{};
  final _nodes = <int, RecordedSemanticsNode>{};
  final _violations = <String>[];
  var _batchCount = 0;

  int get batchCount => _batchCount;
  List<String> get violations => List.unmodifiable(_violations);
  Map<int, RecordedSemanticsNode> get liveNodes => Map.unmodifiable(_nodes);

  void reset() {
    _children.clear();
    _nodes.clear();
    _violations.clear();
    _batchCount = 0;
  }

  ui.SemanticsUpdateBuilder wrap(ui.SemanticsUpdateBuilder inner) =>
      _RecordingSemanticsUpdateBuilder(inner, _commit);

  void _commit(List<RecordedSemanticsNode> batch) {
    _batchCount++;
    if (batch.isEmpty) return;

    final batchViolations = <String>[];
    final seenInBatch = <int>{};
    final candidateChildren = Map<int, List<int>>.of(_children);
    final candidateNodes = Map<int, RecordedSemanticsNode>.of(_nodes);

    for (final node in batch) {
      if (!seenInBatch.add(node.id)) {
        batchViolations.add('Duplicate node ${node.id} in the same batch');
      }
      final uniqueChildren = <int>{};
      for (final childId in node.childrenInTraversalOrder) {
        if (!uniqueChildren.add(childId)) {
          batchViolations.add(
            'Node ${node.id} lists duplicate child $childId in traversal order',
          );
        }
      }
      candidateChildren[node.id] = node.childrenInTraversalOrder;
      candidateNodes[node.id] = node;
    }

    if (!candidateChildren.containsKey(0)) {
      for (final node in batch) {
        batchViolations.add(_orphanMessage(node));
      }
      _violations.addAll(batchViolations);
      return;
    }

    final reachable = <int>{0};
    final parentOf = <int, int>{};
    final queue = <int>[0];
    for (var i = 0; i < queue.length; i++) {
      final parentId = queue[i];
      for (final childId in candidateChildren[parentId] ?? const <int>[]) {
        if (!candidateChildren.containsKey(childId)) {
          batchViolations.add(
            'Node $childId referenced by $parentId is missing from the tree',
          );
        } else if (!reachable.add(childId)) {
          batchViolations.add(
            'Node $childId has multiple parents '
            '(${parentOf[childId]} and $parentId)',
          );
        } else {
          parentOf[childId] = parentId;
          queue.add(childId);
        }
      }
    }

    for (final node in batch) {
      if (node.id != 0 && !reachable.contains(node.id)) {
        batchViolations.add(_orphanMessage(node));
      }
    }

    if (batchViolations.isNotEmpty) {
      _violations.addAll(batchViolations);
      return;
    }

    _children
      ..clear()
      ..addEntries(
        candidateChildren.entries.where((e) => reachable.contains(e.key)),
      );
    _nodes
      ..clear()
      ..addEntries(
        candidateNodes.entries.where((e) => reachable.contains(e.key)),
      );
  }

  static String _orphanMessage(RecordedSemanticsNode node) =>
      '${node.id} will not be in the tree and is not the new root '
      '(traversalParent=${node.traversalParent}, '
      'label="${node.label}", tooltip="${node.tooltip}")';
}

class _RecordingSemanticsUpdateBuilder implements ui.SemanticsUpdateBuilder {
  _RecordingSemanticsUpdateBuilder(this._inner, this._onBuild);

  final ui.SemanticsUpdateBuilder _inner;
  final void Function(List<RecordedSemanticsNode>) _onBuild;
  final _batch = <RecordedSemanticsNode>[];

  @override
  void updateNode({
    required int id,
    required ui.SemanticsFlags flags,
    required int actions,
    required int maxValueLength,
    required int currentValueLength,
    required int textSelectionBase,
    required int textSelectionExtent,
    required int platformViewId,
    required int scrollChildren,
    required int scrollIndex,
    required int traversalParent,
    required double scrollPosition,
    required double scrollExtentMax,
    required double scrollExtentMin,
    required ui.Rect rect,
    required String identifier,
    required String label,
    required List<ui.StringAttribute> labelAttributes,
    required String value,
    required List<ui.StringAttribute> valueAttributes,
    required String increasedValue,
    required List<ui.StringAttribute> increasedValueAttributes,
    required String decreasedValue,
    required List<ui.StringAttribute> decreasedValueAttributes,
    required String hint,
    required List<ui.StringAttribute> hintAttributes,
    required String tooltip,
    required ui.TextDirection? textDirection,
    required Float64List transform,
    required Float64List hitTestTransform,
    required Int32List childrenInTraversalOrder,
    required Int32List childrenInHitTestOrder,
    required Int32List additionalActions,
    int headingLevel = 0,
    String linkUrl = '',
    ui.SemanticsRole role = ui.SemanticsRole.none,
    required List<String>? controlsNodes,
    ui.SemanticsValidationResult validationResult =
        ui.SemanticsValidationResult.none,
    ui.SemanticsHitTestBehavior hitTestBehavior =
        ui.SemanticsHitTestBehavior.defer,
    required ui.SemanticsInputType inputType,
    required ui.Locale? locale,
    required String minValue,
    required String maxValue,
  }) {
    _batch.add((
      id: id,
      traversalParent: traversalParent,
      label: label,
      tooltip: tooltip,
      childrenInTraversalOrder: List<int>.unmodifiable(
        childrenInTraversalOrder,
      ),
    ));
    _inner.updateNode(
      id: id,
      flags: flags,
      actions: actions,
      maxValueLength: maxValueLength,
      currentValueLength: currentValueLength,
      textSelectionBase: textSelectionBase,
      textSelectionExtent: textSelectionExtent,
      platformViewId: platformViewId,
      scrollChildren: scrollChildren,
      scrollIndex: scrollIndex,
      traversalParent: traversalParent,
      scrollPosition: scrollPosition,
      scrollExtentMax: scrollExtentMax,
      scrollExtentMin: scrollExtentMin,
      rect: rect,
      identifier: identifier,
      label: label,
      labelAttributes: labelAttributes,
      value: value,
      valueAttributes: valueAttributes,
      increasedValue: increasedValue,
      increasedValueAttributes: increasedValueAttributes,
      decreasedValue: decreasedValue,
      decreasedValueAttributes: decreasedValueAttributes,
      hint: hint,
      hintAttributes: hintAttributes,
      tooltip: tooltip,
      textDirection: textDirection,
      transform: transform,
      hitTestTransform: hitTestTransform,
      childrenInTraversalOrder: childrenInTraversalOrder,
      childrenInHitTestOrder: childrenInHitTestOrder,
      additionalActions: additionalActions,
      headingLevel: headingLevel,
      linkUrl: linkUrl,
      role: role,
      controlsNodes: controlsNodes,
      validationResult: validationResult,
      hitTestBehavior: hitTestBehavior,
      inputType: inputType,
      locale: locale,
      minValue: minValue,
      maxValue: maxValue,
    );
  }

  @override
  void updateCustomAction({
    required int id,
    String? label,
    String? hint,
    int overrideId = -1,
  }) => _inner.updateCustomAction(
    id: id,
    label: label,
    hint: hint,
    overrideId: overrideId,
  );

  @override
  ui.SemanticsUpdate build() {
    _onBuild(_batch);
    return _inner.build();
  }
}

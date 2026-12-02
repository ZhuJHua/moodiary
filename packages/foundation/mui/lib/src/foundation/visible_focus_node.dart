import 'package:flutter/widgets.dart';

FocusNode visibleFocusNode() {
  final node = FocusNode();
  node.addListener(() {
    if (node.hasPrimaryFocus) node.context?.findRenderObject()?.showOnScreen();
  });
  return node;
}

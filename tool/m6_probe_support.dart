import 'package:material_ui/material_ui.dart';

/// Release-mode observers for the isolated synthetic probes; no test binding.
Element? elementWhere(bool Function(Widget) predicate) {
  Element? found;
  void visit(Element element) {
    if (predicate(element.widget)) found ??= element;
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

bool hasText(String value) =>
    elementWhere((w) => w is Text && w.data == value) != null;

Future<void> waitUntil(
  bool Function() predicate,
  String reason, {
  int seconds = 30,
}) async {
  final clock = Stopwatch()..start();
  while (!predicate()) {
    if (clock.elapsed.inSeconds >= seconds) {
      throw StateError('Timed out: $reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 33));
  }
}

Future<void> activate(String label) async {
  if (label != 'Controls' && !hasText(label) && hasText('Controls')) {
    await activate('Controls');
  }
  await waitUntil(() => hasText(label), label);
  VoidCallback? callback;
  elementWhere((w) => w is Text && w.data == label)!
      .visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is ButtonStyleButton) {
          callback = widget.onPressed;
          return false;
        }
        return true;
      });
  if (callback == null) throw StateError('Enabled button missing: $label');
  callback!();
  await Future<void>.delayed(const Duration(milliseconds: 100));
}

void require(bool value, String reason) {
  if (!value) throw StateError(reason);
}

import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/features/events/presentation/event_editor_list.dart';

void main() {
  testWidgets(
    'management filters expose distinct semantics and archive toggles',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final pendingDatabase = Completer<ApplicationDatabase>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            applicationDatabaseProvider.overrideWith(
              (ref) => pendingDatabase.future,
            ),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: const Scaffold(body: EventEditorList()),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('Lifecycle filter')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Date filter')), findsOneWidget);
      final archive = find.bySemanticsLabel(RegExp('Include archived'));
      expect(archive, findsOneWidget);
      final before = tester.getSemantics(archive);
      expect(
        before.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isFalse,
      );
      // The test view owns this semantics tree, which can differ from the root.
      // ignore: deprecated_member_use
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        before.id,
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(
        tester
            .getSemantics(archive)
            .getSemanticsData()
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
      semantics.dispose();
    },
  );
}

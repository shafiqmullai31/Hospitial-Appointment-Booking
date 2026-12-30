import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hospital_app/core/widgets/form_page.dart';
import 'package:hospital_app/core/widgets/widgets.dart';
import 'package:hospital_app/models/models.dart';

void main() {
  testWidgets('status badge and empty state render', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Column(children: [StatusBadge(AppointmentStatus.pending), Expanded(child: EmptyStateWidget('Nothing'))])));
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Nothing'), findsOneWidget);
  });

  testWidgets('form blocks submit until valid', (tester) async {
    var saved = false;
    await tester.pumpWidget(MaterialApp(
        home: FormPage(title: 't', fields: const [Field('name', 'Name')], onSave: (_) async => saved = true)));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    expect(saved, isFalse);
  });
}

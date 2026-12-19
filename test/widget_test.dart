import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/main.dart';
import 'package:asaaltv2/shell.dart';

void main() {
  testWidgets('App launches on the right first screen', (tester) async {
    await tester.pumpWidget(AsaaltApp(state: AppState()));
    await tester.pump();

    if (kShowOnboarding) {
      // Onboarding on: lands on the welcome screen.
      expect(find.text('Эхлэх'), findsOneWidget);
    } else {
      // Onboarding skipped: lands straight on the main app.
      expect(find.text('Нүүр'), findsOneWidget);
    }
  });

  testWidgets('Shell shows the selected vehicle and bottom tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(home: Shell()),
      ),
    );
    await tester.pump();

    expect(find.text('Миний машин'), findsWidgets);
    expect(find.text('Нүүр'), findsOneWidget);
    expect(find.text('Удирдлага'), findsOneWidget);
  });

  testWidgets('Shell opens on the controls tab', (tester) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(home: Shell()),
      ),
    );
    await tester.pump();

    expect(find.text('Асаахын тулд 2 секунд дарна уу'), findsOneWidget);
    expect(find.text('Түгжих'), findsOneWidget);
    expect(find.text('Тайлах'), findsOneWidget);
  });
}

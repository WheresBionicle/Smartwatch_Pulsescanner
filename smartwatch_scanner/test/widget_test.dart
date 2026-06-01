// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:smartwatch_scanner/main.dart';

void main() {
  testWidgets('App shows scanner and functional state tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Сканер'), findsOneWidget);
    expect(find.text('Состояние'), findsOneWidget);
    expect(find.text('Smartwatch Scanner'), findsOneWidget);
  });
}

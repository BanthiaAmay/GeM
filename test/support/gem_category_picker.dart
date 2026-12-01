import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const kTestIndustry = 'Textiles, Apparel & Packaging';
const kTestCategory = 'A - Twill Jute Bags (V2) ISI Marked to IS 1943';

/// Walks the two-level GeM picker: industry, then a searched category.
Future<void> pickGemCategory(WidgetTester tester) async {
  expect(
    find.text('What industry does your business operate in?'),
    findsOneWidget,
  );
  await tester.ensureVisible(find.text(kTestIndustry));
  await tester.tap(find.text(kTestIndustry));
  await tester.pumpAndSettle();
  expect(
    find.text('Which category best describes what you supply?'),
    findsOneWidget,
  );
  await tester.enterText(find.byType(TextField).first, 'Twill Jute');
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(kTestCategory));
  await tester.tap(find.text(kTestCategory));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Continue'));
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

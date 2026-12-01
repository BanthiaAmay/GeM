import 'support/authenticated_journey_store.dart';
import 'support/gem_category_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gem/features/scroll_hint.dart';
import 'package:gem/main.dart';

// The "GeM bidding" section (turnover, turnover history, past orders) was
// removed from onboarding: "Your business" now leads straight to "Get ready".
void main() {
  ScrollMoreHint.debugDisableBounce = true;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('the authorised-person step leads straight to privacy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = AuthenticatedJourneyStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(SaathiApp(store: s, ready: s.initialize()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Continue'));

    await tester.enterText(find.byType(TextField).first, 'Vijay Kumar');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue'));
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Choose state'));
    await tap(tester, find.text('Andhra Pradesh').last);
    await tester.enterText(find.byType(TextField).last, 'Pune');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue'));
    await tester.enterText(find.byType(TextField).first, 'Asha Textiles');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Proprietorship'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Manufacturing'));
    await tap(tester, find.text('Continue'));
    await pickGemCategory(tester);
    await tap(tester, find.text('Owner / Proprietor'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Yes'));
    await tap(tester, find.text('Continue'));

    expect(find.text('Your information stays yours'), findsOneWidget);
    expect(
      find.text('What’s your business’s annual turnover (latest FY)?'),
      findsNothing,
    );
    expect(s.profile['turnoverLatest'], isNull);
  });
}

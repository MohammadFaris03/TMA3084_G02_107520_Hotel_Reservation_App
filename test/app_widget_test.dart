import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/ai_concierge_page.dart';
import 'package:hotel_reservation_app/auth_page.dart';
import 'package:hotel_reservation_app/booking_form_page.dart';
import 'package:hotel_reservation_app/services/ai_service.dart';

class FakeAiService implements AiService {
  final bool shouldFail;
  FakeAiService({this.shouldFail = false});

  @override
  Future<String> ask(String prompt) async {
    if (shouldFail) {
      throw Exception('Network timeout');
    }
    return 'The Family Room is ideal for 4 guests near UNIMAS.';
  }
}

int _extractRate(WidgetTester tester) {
  final finder = find.textContaining('/ night');
  for (final element in finder.evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? '';
    final match = RegExp(r'RM\s*(\d+)\s*/\s*night').firstMatch(data);
    if (match != null) {
      return int.parse(match.group(1)!);
    }
  }
  throw TestFailure('Could not find displayed room rate');
}

void main() {
  group('AI Concierge Widget Tests', () {
    testWidgets('displays question and Gemini reply on success', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: AiConciergePage(aiService: FakeAiService())),
      );

      await tester.enterText(
        find.byKey(const Key('gemini_prompt_field')),
        'Best room for 4 guests?',
      );
      await tester.tap(find.byKey(const Key('gemini_ask_button')));
      await tester.pumpAndSettle();

      expect(find.text('Question: Best room for 4 guests?'), findsOneWidget);
      expect(
        find.text('The Family Room is ideal for 4 guests near UNIMAS.'),
        findsOneWidget,
      );
    });

    testWidgets('displays error card when Gemini throws an exception', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AiConciergePage(aiService: FakeAiService(shouldFail: true)),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('gemini_prompt_field')),
        'Any discounts?',
      );
      await tester.tap(find.byKey(const Key('gemini_ask_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not reach Gemini:'), findsOneWidget);
    });
  });

  group('AuthPage Widget Tests', () {
    testWidgets('toggles between Sign In and Create Account modes', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthPage()));

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);

      await tester.tap(find.text("Don't have an account? Sign Up"));
      await tester.pumpAndSettle();

      expect(find.text('Register Guest Account'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Sign Up'), findsOneWidget);
    });
  });

  group('BookingFormPage Widget Tests', () {
    testWidgets(
      'updates estimated total when switching room type and breakfast',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: BookingFormPage()));

        expect(find.text('RM 180 / night'), findsOneWidget);

        final familyButton = find.text('Family');
        await tester.ensureVisible(familyButton);
        await tester.tap(familyButton);
        await tester.pumpAndSettle();

        final familyRate = _extractRate(tester);
        expect(familyRate, greaterThan(180));

        final breakfastSwitch = find.byType(Switch);
        await tester.ensureVisible(breakfastSwitch);
        await tester.tap(breakfastSwitch);
        await tester.pumpAndSettle();

        expect(find.text('RM ${familyRate + 50} / night'), findsOneWidget);
      },
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/ai_concierge_page.dart';
import 'package:hotel_reservation_app/booking_form_page.dart';
import 'package:hotel_reservation_app/services/ai_service.dart';
import 'package:integration_test/integration_test.dart';

class _StubAiService implements AiService {
  @override
  Future<String> ask(String prompt) async =>
      'Double Room at RM 180/night is recommended.';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('End-to-end booking selection and AI concierge flow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const BookingFormPage(),
        routes: {'/ai': (_) => AiConciergePage(aiService: _StubAiService())},
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Faris');
    await tester.enterText(find.byType(TextField).at(1), '0123456789');
    await tester.tap(find.text('Single'));
    await tester.pumpAndSettle();
    expect(find.text('RM 120 / night'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(home: AiConciergePage(aiService: _StubAiService())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('gemini_prompt_field')),
      'Recommend a room',
    );
    await tester.tap(find.byKey(const Key('gemini_ask_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Double Room at RM 180/night'), findsOneWidget);
  });
}

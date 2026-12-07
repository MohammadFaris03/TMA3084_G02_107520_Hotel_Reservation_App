import 'package:firebase_ai/firebase_ai.dart';

abstract class AiService {
  Future<String> ask(String prompt);
}

class FirebaseAiService implements AiService {
  final GenerativeModel _model;

  FirebaseAiService({String modelName = 'gemini-3.5-flash-lite'})
    : _model = FirebaseAI.googleAI().generativeModel(model: modelName);

  @override
  Future<String> ask(String prompt) async {
    final response = await _model.generateContent([Content.text(prompt)]);
    return response.text ?? 'No response generated.';
  }
}

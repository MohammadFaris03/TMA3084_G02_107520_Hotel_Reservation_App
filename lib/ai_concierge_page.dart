import 'package:flutter/material.dart';

import 'services/ai_service.dart';

class AiConciergePage extends StatefulWidget {
  final AiService? aiService;

  const AiConciergePage({super.key, this.aiService});

  @override
  State<AiConciergePage> createState() => _AiConciergePageState();
}

class _AiConciergePageState extends State<AiConciergePage> {
  late final AiService _aiService = widget.aiService ?? FirebaseAiService();
  final _promptController = TextEditingController();

  bool _loading = false;
  String? _askedQuestion;
  String? _answer;
  String? _error;

  Future<void> _askGemini() async {
    final question = _promptController.text.trim();
    if (question.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
      _askedQuestion = question;
      _answer = null;
    });

    try {
      final reply = await _aiService.ask(
        'You are a helpful hotel concierge near UNIMAS in Kota Samarahan, Sarawak. '
        'Answer concisely: $question',
      );
      if (!mounted) return;
      setState(() => _answer = reply);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not reach Gemini: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Hotel Concierge'),
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('gemini_prompt_field'),
              controller: _promptController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ask Gemini about hotels or rooms',
                hintText: 'e.g., Which room type is best for a family of 4?',
                prefixIcon: Icon(Icons.auto_awesome),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('gemini_ask_button'),
              onPressed: _loading ? null : _askGemini,
              icon: _loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(_loading ? 'Asking Gemini...' : 'Ask Gemini'),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Card(
                color: colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _error!,
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                ),
              ),
            if (_answer != null)
              Expanded(
                child: SingleChildScrollView(
                  child: Card(
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Question: $_askedQuestion',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const Divider(height: 20),
                          Text(
                            _answer!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

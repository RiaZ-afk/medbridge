import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/tcm_ai/data/prompts/tcm_ai_prompts.dart';
import 'package:my_app/features/tcm_ai/domain/models/tcm_ai_request.dart';

void main() {
  group('TcmAiPrompts', () {
    test('system prompt includes safety rules', () {
      final prompt = TcmAiPrompts.getSystemPrompt();
      
      expect(prompt.contains('NEVER diagnose'), true);
      expect(prompt.contains('NEVER provide specific dosing'), true);
      expect(prompt.contains('red flags'), true);
    });

    test('user prompt includes main concern', () {
      final request = TcmAiRequest(
        mainConcern: 'headache',
      );
      
      final prompt = TcmAiPrompts.buildUserPrompt(request);
      
      expect(prompt.contains('headache'), true);
    });

    test('user prompt includes age range when provided', () {
      final request = TcmAiRequest(
        mainConcern: 'headache',
        ageRange: AgeRange.child,
      );
      
      final prompt = TcmAiPrompts.buildUserPrompt(request);
      
      expect(prompt.contains('child'), true);
      expect(prompt.contains('parental/guardian'), true);
    });

    test('user prompt flags emergency indicators', () {
      final request = TcmAiRequest(
        mainConcern: 'chest pain',
      );
      
      final prompt = TcmAiPrompts.buildUserPrompt(request);
      
      expect(prompt.contains('URGENT'), true);
    });
  });
}


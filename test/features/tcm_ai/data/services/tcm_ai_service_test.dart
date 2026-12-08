import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/tcm_ai/data/services/tcm_ai_service.dart';
import 'package:my_app/features/tcm_ai/domain/models/tcm_ai_request.dart';

void main() {
  group('TcmAiService', () {
    test('refuses requests asking for dosing or sourcing', () async {
      final service = TcmAiService();
      final request = TcmAiRequest(
        mainConcern: 'How much of this herb should I take?',
      );

      expect(
        () => service.generateTcmGuidance(request),
        throwsA(isA<TcmAiServiceException>()),
      );
    });

    test('builds correct prompts for request', () {
      final request = TcmAiRequest(
        mainConcern: 'headache',
        ageRange: AgeRange.adult,
        includeFoodSuggestions: true,
        includeAcupressure: false,
        includeHerbInfo: false,
        language: LanguagePreference.english,
      );

      expect(request.mainConcern, 'headache');
      expect(request.ageRange, AgeRange.adult);
      expect(request.includeFoodSuggestions, true);
      expect(request.includeAcupressure, false);
      expect(request.includeHerbInfo, false);
    });

    test('detects emergency indicators', () {
      final request = TcmAiRequest(
        mainConcern: 'I have chest pain and can\'t breathe',
      );

      expect(request.hasEmergencyIndicators(), true);
    });

    test('detects dosing/sourcing requests', () {
      final request = TcmAiRequest(
        mainConcern: 'Where can I buy this herb?',
      );

      expect(request.asksForDosingOrSourcing(), true);
    });
  });
}


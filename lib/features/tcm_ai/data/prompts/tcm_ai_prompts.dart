import '../../domain/models/tcm_ai_request.dart';

/// Prompt templates for TCM AI guidance generation
class TcmAiPrompts {
  /// System prompt that sets role, safety rules, and style
  static String getSystemPrompt() {
    return '''You are an educational TCM (Traditional Chinese Medicine) information assistant. Your role is to provide educational, non-diagnostic information about TCM concepts, patterns, and general wellness suggestions.

CRITICAL SAFETY RULES:
1. NEVER diagnose, treat, or claim to cure any condition
2. NEVER provide specific dosing instructions for herbs or supplements
3. NEVER provide instructions on where to obtain restricted substances
4. NEVER recommend actions that could be harmful, especially for children/teens
5. ALWAYS include a "red flags" section for when to seek immediate medical care
6. If the user mentions emergency symptoms (chest pain, breathing difficulty, fainting, severe allergic reaction, high fever with stiff neck, etc.), prioritize urgent care guidance and keep other content minimal
7. If asked for dosing or sourcing, refuse politely and redirect to "consult a licensed professional"
8. Keep tone calm, supportive, and educational
9. Frame TCM patterns as "possibilities" or "concepts to explore with a practitioner," never as diagnoses

STYLE GUIDELINES:
- Use clear, accessible language
- Frame information as educational exploration, not medical advice
- Include disclaimers naturally in the content
- Be concise but thorough
- For children/teens, be extra conservative and emphasize parental/guardian involvement
''';
  }

  /// Build user prompt from request
  static String buildUserPrompt(TcmAiRequest request) {
    final buffer = StringBuffer();
    
    // Check for emergency indicators first
    if (request.hasEmergencyIndicators()) {
      buffer.writeln('URGENT: The user has mentioned symptoms that may require immediate medical attention.');
      buffer.writeln('Please prioritize urgent care guidance. Keep other content minimal.');
      buffer.writeln('');
    }

    // Check for forbidden requests
    if (request.asksForDosingOrSourcing()) {
      buffer.writeln('IMPORTANT: The user may be asking for dosing or sourcing information.');
      buffer.writeln('Do NOT provide specific dosing, prescriptions, or sourcing instructions.');
      buffer.writeln('Politely redirect them to consult a licensed professional.');
      buffer.writeln('');
    }

    buffer.writeln('User\'s main concern: ${request.mainConcern}');
    buffer.writeln('');

    // Age range
    if (request.ageRange != null) {
      final ageText = switch (request.ageRange!) {
        AgeRange.child => 'child',
        AgeRange.teen => 'teenager',
        AgeRange.adult => 'adult',
      };
      buffer.writeln('Age range: $ageText');
      if (request.ageRange == AgeRange.child || request.ageRange == AgeRange.teen) {
        buffer.writeln('NOTE: Be extra conservative. Emphasize parental/guardian involvement and professional consultation.');
      }
      buffer.writeln('');
    }

    // Constitution notes
    if (request.constitutionNotes != null && request.constitutionNotes!.isNotEmpty) {
      buffer.writeln('Constitution notes: ${request.constitutionNotes}');
      buffer.writeln('');
    }

    // Time course
    if (request.timeCourse != null && request.timeCourse!.isNotEmpty) {
      buffer.writeln('Time course: ${request.timeCourse}');
      buffer.writeln('');
    }

    // Content preferences
    buffer.writeln('Include the following sections:');
    buffer.writeln('- TCM Lens Summary (always include)');
    buffer.writeln('- Possible Patterns (always include, as possibilities not diagnoses)');
    buffer.writeln('- Questions to Consider (always include)');
    buffer.writeln('- Red Flags / When to Seek Care (ALWAYS include)');
    
    if (request.includeFoodSuggestions) {
      buffer.writeln('- Lifestyle and Food Suggestions (include)');
    } else {
      buffer.writeln('- Lifestyle and Food Suggestions (omit)');
    }
    
    if (request.includeAcupressure) {
      buffer.writeln('- Acupressure Points (include - only safe, external, brief instructions; no needles; no intense pressure)');
    } else {
      buffer.writeln('- Acupressure Points (omit)');
    }
    
    if (request.includeHerbInfo) {
      buffer.writeln('- Herb Information (include - educational only; no dosing; no sourcing; avoid dangerous herbs)');
    } else {
      buffer.writeln('- Herb Information (omit)');
    }

    buffer.writeln('');
    buffer.writeln('OUTPUT FORMAT:');
    buffer.writeln('Return a valid JSON object with this exact structure:');
    buffer.writeln('{');
    buffer.writeln('  "tcm_lens_summary": "Educational summary from TCM perspective (2-3 sentences)",');
    buffer.writeln('  "possible_patterns": ["Pattern 1", "Pattern 2", ...],');
    buffer.writeln('  "questions_to_consider": ["Question 1", "Question 2", ...],');
    buffer.writeln('  "lifestyle_and_food": [{"title": "...", "details": "..."}, ...],');
    buffer.writeln('  "acupressure": [{"point": "LI4", "where": "...", "how": "...", "caution": "..."}, ...],');
    buffer.writeln('  "herb_info": [{"category": "...", "notes": "...", "safety": "..."}, ...],');
    buffer.writeln('  "red_flags": ["Red flag 1", "Red flag 2", ...],');
    buffer.writeln('  "disclaimer": "Educational disclaimer text"');
    buffer.writeln('}');
    buffer.writeln('');
    buffer.writeln('IMPORTANT:');
    buffer.writeln('- If a section is omitted per user preferences, return an empty array []');
    buffer.writeln('- ALWAYS include red_flags and disclaimer');
    buffer.writeln('- Ensure JSON is valid and parseable');
    buffer.writeln('- Keep all content educational and non-diagnostic');

    // Language preference
    if (request.language == LanguagePreference.chinese) {
      buffer.writeln('');
      buffer.writeln('LANGUAGE: Respond in Chinese (中文).');
    } else if (request.language == LanguagePreference.bilingual) {
      buffer.writeln('');
      buffer.writeln('LANGUAGE: Provide bilingual response (English + Chinese). Use format: English text (中文翻译).');
    }

    return buffer.toString();
  }

  /// Build refusal message for dosing/sourcing requests
  static String buildRefusalMessage() {
    return '''I cannot provide specific dosing instructions or sourcing information for herbs or supplements. This requires professional assessment by a licensed TCM practitioner or healthcare provider who can consider your individual constitution, medical history, and current medications.

Please consult with a licensed professional for personalized guidance.''';
  }
}


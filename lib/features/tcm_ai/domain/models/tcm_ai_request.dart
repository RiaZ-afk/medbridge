/// Request model for TCM AI guidance
class TcmAiRequest {
  final String mainConcern;
  final AgeRange? ageRange;
  final String? constitutionNotes;
  final String? timeCourse;
  final bool includeFoodSuggestions;
  final bool includeAcupressure;
  final bool includeHerbInfo;
  final LanguagePreference language;

  const TcmAiRequest({
    required this.mainConcern,
    this.ageRange,
    this.constitutionNotes,
    this.timeCourse,
    this.includeFoodSuggestions = true,
    this.includeAcupressure = false,
    this.includeHerbInfo = false,
    this.language = LanguagePreference.english,
  });

  /// Check if request contains emergency-like symptoms
  /// Returns true if urgent care guidance should be prioritized
  bool hasEmergencyIndicators() {
    final concernLower = mainConcern.toLowerCase();
    final emergencyKeywords = [
      'chest pain',
      'heart attack',
      'can\'t breathe',
      'difficulty breathing',
      'shortness of breath',
      'fainting',
      'unconscious',
      'severe allergic reaction',
      'anaphylaxis',
      'high fever',
      'stiff neck',
      'severe headache',
      'severe pain',
      'severe bleeding',
      'severe injury',
      'poisoning',
      'overdose',
      'suicide',
      'self harm',
    ];
    return emergencyKeywords.any((keyword) => concernLower.contains(keyword));
  }

  /// Check if request asks for dosing or sourcing
  bool asksForDosingOrSourcing() {
    final concernLower = mainConcern.toLowerCase();
    final forbiddenKeywords = [
      'how much',
      'dose',
      'dosage',
      'where to buy',
      'where can i get',
      'prescription',
      'how many',
      'how often',
    ];
    return forbiddenKeywords.any((keyword) => concernLower.contains(keyword));
  }
}

enum AgeRange {
  child,
  teen,
  adult,
}

enum LanguagePreference {
  english,
  chinese,
  bilingual,
}


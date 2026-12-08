/// TCM Education Card Model
/// Represents a Traditional Chinese Medicine concept card for educational purposes
class TcmCard {
  final String id;
  final String titleZh;
  final String titleEn;
  final String conceptZh;
  final String conceptEn;
  final List<String> commonContextZh;
  final List<String> commonContextEn;
  final List<String> contraindicationsZh;
  final List<String> contraindicationsEn;
  final List<String> westernCareTipZh;
  final List<String> westernCareTipEn;
  final List<String> tags;
  final List<double> embedding; // Vector embedding for similarity search

  const TcmCard({
    required this.id,
    required this.titleZh,
    required this.titleEn,
    required this.conceptZh,
    required this.conceptEn,
    required this.commonContextZh,
    required this.commonContextEn,
    required this.contraindicationsZh,
    required this.contraindicationsEn,
    required this.westernCareTipZh,
    required this.westernCareTipEn,
    required this.tags,
    required this.embedding,
  });

  /// Create from JSON
  factory TcmCard.fromJson(Map<String, dynamic> json) {
    return TcmCard(
      id: json['id'] as String,
      titleZh: json['title_zh'] as String,
      titleEn: json['title_en'] as String,
      conceptZh: json['concept_zh'] as String,
      conceptEn: json['concept_en'] as String,
      commonContextZh: List<String>.from(json['common_context_zh'] as List),
      commonContextEn: List<String>.from(json['common_context_en'] as List),
      contraindicationsZh: List<String>.from(json['contraindications_zh'] as List),
      contraindicationsEn: List<String>.from(json['contraindications_en'] as List),
      westernCareTipZh: List<String>.from(json['western_care_tip_zh'] as List),
      westernCareTipEn: List<String>.from(json['western_care_tip_en'] as List),
      tags: List<String>.from(json['tags'] as List),
      embedding: List<double>.from(json['embedding'] as List),
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title_zh': titleZh,
      'title_en': titleEn,
      'concept_zh': conceptZh,
      'concept_en': conceptEn,
      'common_context_zh': commonContextZh,
      'common_context_en': commonContextEn,
      'contraindications_zh': contraindicationsZh,
      'contraindications_en': contraindicationsEn,
      'western_care_tip_zh': westernCareTipZh,
      'western_care_tip_en': westernCareTipEn,
      'tags': tags,
      'embedding': embedding,
    };
  }

  /// Get title based on language
  String getTitle(bool isChinese) => isChinese ? titleZh : titleEn;

  /// Get concept based on language
  String getConcept(bool isChinese) => isChinese ? conceptZh : conceptEn;

  /// Get common context based on language
  List<String> getCommonContext(bool isChinese) =>
      isChinese ? commonContextZh : commonContextEn;

  /// Get contraindications based on language
  List<String> getContraindications(bool isChinese) =>
      isChinese ? contraindicationsZh : contraindicationsEn;

  /// Get western care tips based on language
  List<String> getWesternCareTips(bool isChinese) =>
      isChinese ? westernCareTipZh : westernCareTipEn;
}


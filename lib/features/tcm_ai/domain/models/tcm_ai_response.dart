/// Response model for TCM AI guidance
class TcmAiResponse {
  final String tcmLensSummary;
  final List<String> possiblePatterns;
  final List<String> questionsToConsider;
  final List<LifestyleFoodItem> lifestyleAndFood;
  final List<AcupressurePoint> acupressure;
  final List<HerbInfo> herbInfo;
  final List<String> redFlags;
  final String disclaimer;

  const TcmAiResponse({
    required this.tcmLensSummary,
    required this.possiblePatterns,
    required this.questionsToConsider,
    required this.lifestyleAndFood,
    required this.acupressure,
    required this.herbInfo,
    required this.redFlags,
    required this.disclaimer,
  });

  factory TcmAiResponse.fromJson(Map<String, dynamic> json) {
    return TcmAiResponse(
      tcmLensSummary: json['tcm_lens_summary'] as String? ?? '',
      possiblePatterns: (json['possible_patterns'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      questionsToConsider:
          (json['questions_to_consider'] as List<dynamic>?)
                  ?.map((e) => e as String)
                  .toList() ??
              [],
      lifestyleAndFood: (json['lifestyle_and_food'] as List<dynamic>?)
              ?.map((e) => LifestyleFoodItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      acupressure: (json['acupressure'] as List<dynamic>?)
              ?.map((e) => AcupressurePoint.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      herbInfo: (json['herb_info'] as List<dynamic>?)
              ?.map((e) => HerbInfo.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      redFlags: (json['red_flags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      disclaimer: json['disclaimer'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tcm_lens_summary': tcmLensSummary,
      'possible_patterns': possiblePatterns,
      'questions_to_consider': questionsToConsider,
      'lifestyle_and_food': lifestyleAndFood.map((e) => e.toJson()).toList(),
      'acupressure': acupressure.map((e) => e.toJson()).toList(),
      'herb_info': herbInfo.map((e) => e.toJson()).toList(),
      'red_flags': redFlags,
      'disclaimer': disclaimer,
    };
  }
}

class LifestyleFoodItem {
  final String title;
  final String details;

  const LifestyleFoodItem({
    required this.title,
    required this.details,
  });

  factory LifestyleFoodItem.fromJson(Map<String, dynamic> json) {
    return LifestyleFoodItem(
      title: json['title'] as String? ?? '',
      details: json['details'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'details': details,
    };
  }
}

class AcupressurePoint {
  final String point;
  final String where;
  final String how;
  final String caution;

  const AcupressurePoint({
    required this.point,
    required this.where,
    required this.how,
    required this.caution,
  });

  factory AcupressurePoint.fromJson(Map<String, dynamic> json) {
    return AcupressurePoint(
      point: json['point'] as String? ?? '',
      where: json['where'] as String? ?? '',
      how: json['how'] as String? ?? '',
      caution: json['caution'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'point': point,
      'where': where,
      'how': how,
      'caution': caution,
    };
  }
}

class HerbInfo {
  final String category;
  final String notes;
  final String safety;

  const HerbInfo({
    required this.category,
    required this.notes,
    required this.safety,
  });

  factory HerbInfo.fromJson(Map<String, dynamic> json) {
    return HerbInfo(
      category: json['category'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      safety: json['safety'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'category': category,
      'notes': notes,
      'safety': safety,
    };
  }
}


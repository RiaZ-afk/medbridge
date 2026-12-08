/// Repository interface for Medbridge data access
/// This provides a clean abstraction over the database implementation
abstract class MedbridgeRepository {
  // Medication operations
  Future<List<MedicationResult>> searchMedications(
    String query, {
    MedicationSortBy sortBy = MedicationSortBy.nameEn,
    MedicationFilters? filters,
  });
  
  Future<MedicationResult?> getMedicationById(String id);
  
  // Medical term operations
  Future<List<TermResult>> searchTerms(String query);
  
  Future<TermResult?> getTermById(String id);
  
  // Favorite operations
  Future<void> toggleFavorite(String itemType, String itemId);
  
  Future<List<FavoriteResult>> getFavorites();
  
  Future<bool> isFavorite(String itemType, String itemId);
  
  // Search history operations
  Future<void> logSearch(String query, {String? resultType, String? resultId});
  
  Future<List<SearchHistoryResult>> getSearchHistory({int limit = 50});
  
  // TCM links operations
  Future<TcmLinkResult?> getTcmLink(String refType, String refId);
  
  // Add operations
  Future<String> addMedication({
    required String nameEn,
    required String nameZh,
    String? formula,
    required String uses,
    String? usesZh,
    String? howItWorks,
    String? howItWorksZh,
    required String sideEffects,
    String? sideEffectsZh,
    String? interestingFact,
    String? interestingFactZh,
    String? rxcui,
    String? ingredientName,
    String? formulationType,
    bool hasCuratedContent = true,
  });
  
  Future<String> addTerm({
    required String termEn,
    required String termZh,
    required String definitionEn,
    required String definitionZh,
    List<String>? synonyms,
  });
  
  // Close database connection
  Future<void> close();
}

/// Medication search result
class MedicationResult {
  final String id;
  final String nameEn;
  final String nameZh;
  final String? formula;
  final String uses;
  final String? usesZh;
  final String? howItWorks;
  final String? howItWorksZh;
  final String sideEffects;
  final String? sideEffectsZh;
  final String? interestingFact;
  final String? interestingFactZh;
  final bool isFavorite;
  // RxNorm metadata
  final String? rxcui; // RxNorm concept unique identifier
  final String? ingredientName; // Normalized ingredient name for grouping
  final String? formulationType; // 'ingredient', 'formulation', 'combination'
  final bool hasCuratedContent; // Whether this has curated Medbridge content

  MedicationResult({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    this.formula,
    required this.uses,
    this.usesZh,
    this.howItWorks,
    this.howItWorksZh,
    required this.sideEffects,
    this.sideEffectsZh,
    this.interestingFact,
    this.interestingFactZh,
    this.isFavorite = false,
    this.rxcui,
    this.ingredientName,
    this.formulationType,
    this.hasCuratedContent = true,
  });
  
  /// Check if this is an ingredient-level medication
  bool get isIngredient => formulationType == null || formulationType == 'ingredient';
  
  /// Check if this is a formulation variant
  bool get isFormulation => formulationType == 'formulation';
  
  /// Check if this is a combination product
  bool get isCombination => formulationType == 'combination';
}

/// Medical term search result
class TermResult {
  final String id;
  final String termEn;
  final String termZh;
  final String definitionEn;
  final String definitionZh;
  final List<String> synonyms;
  final bool isFavorite;

  TermResult({
    required this.id,
    required this.termEn,
    required this.termZh,
    required this.definitionEn,
    required this.definitionZh,
    this.synonyms = const [],
    this.isFavorite = false,
  });
}

/// Favorite result
class FavoriteResult {
  final String itemType; // 'medication' or 'term'
  final String itemId;
  final String? nameEn;
  final String? nameZh;
  final DateTime createdAt;

  FavoriteResult({
    required this.itemType,
    required this.itemId,
    this.nameEn,
    this.nameZh,
    required this.createdAt,
  });
}

/// Search history result
class SearchHistoryResult {
  final int id;
  final String query;
  final String? resultType;
  final String? resultId;
  final DateTime searchedAt;

  SearchHistoryResult({
    required this.id,
    required this.query,
    this.resultType,
    this.resultId,
    required this.searchedAt,
  });
}

/// TCM link result
class TcmLinkResult {
  final int id;
  final String refType;
  final String refId;
  final String? tcmAdviceZh;
  final String? tcmAdviceEn;

  TcmLinkResult({
    required this.id,
    required this.refType,
    required this.refId,
    this.tcmAdviceZh,
    this.tcmAdviceEn,
  });
}

/// Medication sort options
enum MedicationSortBy {
  nameEn,
  nameZh,
  createdAt,
}

/// Medication filters
class MedicationFilters {
  final bool? favoritesOnly;

  MedicationFilters({this.favoritesOnly});
}


import 'package:drift/drift.dart';
import '../db/app_database.dart';
import 'medbridge_repository.dart';

/// Drift-based implementation of MedbridgeRepository
class DriftMedbridgeRepository implements MedbridgeRepository {
  final AppDatabase _db;

  DriftMedbridgeRepository(this._db);

  @override
  Future<List<MedicationResult>> searchMedications(
    String query, {
    MedicationSortBy sortBy = MedicationSortBy.nameEn,
    MedicationFilters? filters,
  }) async {
    var selectQuery = _db.select(_db.medications);
    
    // If query is not empty, filter by name
    if (query.isNotEmpty) {
      final queryLower = query.toLowerCase();
      selectQuery = selectQuery..where((tbl) => 
        tbl.nameEn.lower().contains(queryLower) |
        tbl.nameZh.contains(query));
    }

    // Apply filters
    if (filters?.favoritesOnly == true) {
      final favoriteIds = await (_db.select(_db.userFavorites)
            ..where((tbl) => tbl.itemType.equals('medication')))
          .get();
      final favoriteIdSet = favoriteIds.map((f) => f.itemId).toSet();
      selectQuery = selectQuery..where((tbl) => tbl.id.isIn(favoriteIdSet));
    }

    // Apply sorting
    switch (sortBy) {
      case MedicationSortBy.nameEn:
        selectQuery = selectQuery..orderBy([(tbl) => OrderingTerm(expression: tbl.nameEn)]);
        break;
      case MedicationSortBy.nameZh:
        selectQuery = selectQuery..orderBy([(tbl) => OrderingTerm(expression: tbl.nameZh)]);
        break;
      case MedicationSortBy.createdAt:
        selectQuery = selectQuery..orderBy([(tbl) => OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc)]);
        break;
    }

    final medications = await selectQuery.get();
    
    // Get favorite status for each medication
    final favoriteIds = await (_db.select(_db.userFavorites)
          ..where((tbl) => tbl.itemType.equals('medication')))
        .get();
    final favoriteIdSet = favoriteIds.map((f) => f.itemId).toSet();

    return medications.map((med) {
      return MedicationResult(
        id: med.id,
        nameEn: med.nameEn,
        nameZh: med.nameZh,
        formula: med.formula,
        uses: med.uses,
        usesZh: med.usesZh,
        howItWorks: med.howItWorks,
        howItWorksZh: med.howItWorksZh,
        sideEffects: med.sideEffects,
        sideEffectsZh: med.sideEffectsZh,
        interestingFact: med.interestingFact,
        interestingFactZh: med.interestingFactZh,
        isFavorite: favoriteIdSet.contains(med.id),
        rxcui: med.rxcui,
        ingredientName: med.ingredientName,
        formulationType: med.formulationType,
        hasCuratedContent: med.hasCuratedContent == 'true',
      );
    }).toList();
  }

  @override
  Future<MedicationResult?> getMedicationById(String id) async {
    final med = await (_db.select(_db.medications)
          ..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();

    if (med == null) return null;

    final isFav = await isFavorite('medication', id);

    return MedicationResult(
      id: med.id,
      nameEn: med.nameEn,
      nameZh: med.nameZh,
      formula: med.formula,
      uses: med.uses,
      usesZh: med.usesZh,
      howItWorks: med.howItWorks,
      howItWorksZh: med.howItWorksZh,
      sideEffects: med.sideEffects,
      sideEffectsZh: med.sideEffectsZh,
      interestingFact: med.interestingFact,
      interestingFactZh: med.interestingFactZh,
      isFavorite: isFav,
      rxcui: med.rxcui,
      ingredientName: med.ingredientName,
      formulationType: med.formulationType,
      hasCuratedContent: med.hasCuratedContent == 'true',
    );
  }

  @override
  Future<List<TermResult>> searchTerms(String query) async {
    if (query.isEmpty) {
      return [];
    }

    final queryLower = query.toLowerCase();
    
    // Search in term names and synonyms
    final terms = await (_db.select(_db.medicalTerms)
          ..where((tbl) => 
            tbl.termEn.lower().contains(queryLower) |
            tbl.termZh.contains(query))
          ..orderBy([(tbl) => OrderingTerm(expression: tbl.termEn)]))
        .get();

    // Get synonyms for each term
    final termIds = terms.map((t) => t.id).toList();
    final synonyms = await (_db.select(_db.termSynonyms)
          ..where((tbl) => tbl.termId.isIn(termIds)))
        .get();

    final synonymsByTermId = <String, List<String>>{};
    for (final syn in synonyms) {
      synonymsByTermId.putIfAbsent(syn.termId, () => []).add(syn.synonym);
    }

    // Get favorite status
    final favoriteIds = await (_db.select(_db.userFavorites)
          ..where((tbl) => tbl.itemType.equals('term')))
        .get();
    final favoriteIdSet = favoriteIds.map((f) => f.itemId).toSet();

    return terms.map((term) {
      return TermResult(
        id: term.id,
        termEn: term.termEn,
        termZh: term.termZh,
        definitionEn: term.definitionEn,
        definitionZh: term.definitionZh,
        synonyms: synonymsByTermId[term.id] ?? [],
        isFavorite: favoriteIdSet.contains(term.id),
      );
    }).toList();
  }

  @override
  Future<TermResult?> getTermById(String id) async {
    final term = await (_db.select(_db.medicalTerms)
          ..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();

    if (term == null) return null;

    // Get synonyms
    final synonyms = await (_db.select(_db.termSynonyms)
          ..where((tbl) => tbl.termId.equals(id)))
        .get();

    final isFav = await isFavorite('term', id);

    return TermResult(
      id: term.id,
      termEn: term.termEn,
      termZh: term.termZh,
      definitionEn: term.definitionEn,
      definitionZh: term.definitionZh,
      synonyms: synonyms.map((s) => s.synonym).toList(),
      isFavorite: isFav,
    );
  }

  @override
  Future<void> toggleFavorite(String itemType, String itemId) async {
    final existing = await (_db.select(_db.userFavorites)
          ..where((tbl) => tbl.itemType.equals(itemType) & tbl.itemId.equals(itemId)))
        .getSingleOrNull();

    if (existing != null) {
      // Remove favorite
      await (_db.delete(_db.userFavorites)
            ..where((tbl) => tbl.itemType.equals(itemType) & tbl.itemId.equals(itemId)))
          .go();
    } else {
      // Add favorite
      await _db.into(_db.userFavorites).insert(
        UserFavoritesCompanion.insert(
          itemType: itemType,
          itemId: itemId,
        ),
      );
    }
  }

  @override
  Future<List<FavoriteResult>> getFavorites() async {
    final favorites = await (_db.select(_db.userFavorites)
          ..orderBy([(tbl) => OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc)]))
        .get();

    final results = <FavoriteResult>[];

    for (final fav in favorites) {
      String? nameEn;
      String? nameZh;

      if (fav.itemType == 'medication') {
        final med = await (_db.select(_db.medications)
              ..where((tbl) => tbl.id.equals(fav.itemId)))
            .getSingleOrNull();
        nameEn = med?.nameEn;
        nameZh = med?.nameZh;
      } else if (fav.itemType == 'term') {
        final term = await (_db.select(_db.medicalTerms)
              ..where((tbl) => tbl.id.equals(fav.itemId)))
            .getSingleOrNull();
        nameEn = term?.termEn;
        nameZh = term?.termZh;
      }

      results.add(FavoriteResult(
        itemType: fav.itemType,
        itemId: fav.itemId,
        nameEn: nameEn,
        nameZh: nameZh,
        createdAt: fav.createdAt,
      ));
    }

    return results;
  }

  @override
  Future<bool> isFavorite(String itemType, String itemId) async {
    final favorite = await (_db.select(_db.userFavorites)
          ..where((tbl) => tbl.itemType.equals(itemType) & tbl.itemId.equals(itemId)))
        .getSingleOrNull();
    return favorite != null;
  }

  @override
  Future<void> logSearch(String query, {String? resultType, String? resultId}) async {
    await _db.into(_db.searchHistory).insert(
      SearchHistoryCompanion.insert(
        query: query,
        resultType: Value(resultType),
        resultId: Value(resultId),
      ),
    );
  }

  @override
  Future<List<SearchHistoryResult>> getSearchHistory({int limit = 50}) async {
    final history = await (_db.select(_db.searchHistory)
          ..orderBy([(tbl) => OrderingTerm(expression: tbl.searchedAt, mode: OrderingMode.desc)])
          ..limit(limit))
        .get();

    return history.map((h) {
      return SearchHistoryResult(
        id: h.id,
        query: h.query,
        resultType: h.resultType,
        resultId: h.resultId,
        searchedAt: h.searchedAt,
      );
    }).toList();
  }

  @override
  Future<TcmLinkResult?> getTcmLink(String refType, String refId) async {
    final link = await (_db.select(_db.tcmLinks)
          ..where((tbl) => tbl.refType.equals(refType) & tbl.refId.equals(refId)))
        .getSingleOrNull();

    if (link == null) return null;

    return TcmLinkResult(
      id: link.id,
      refType: link.refType,
      refId: link.refId,
      tcmAdviceZh: link.tcmAdviceZh,
      tcmAdviceEn: link.tcmAdviceEn,
    );
  }

  @override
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
  }) async {
    // Generate ID from name (lowercase, replace spaces with underscores)
    final id = nameEn.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    
    await _db.into(_db.medications).insert(
      MedicationsCompanion.insert(
        id: id,
        nameEn: nameEn,
        nameZh: nameZh,
        formula: Value(formula),
        uses: uses,
        usesZh: Value(usesZh),
        howItWorks: Value(howItWorks),
        howItWorksZh: Value(howItWorksZh),
        sideEffects: sideEffects,
        sideEffectsZh: Value(sideEffectsZh),
        interestingFact: Value(interestingFact),
        interestingFactZh: Value(interestingFactZh),
        rxcui: Value(rxcui),
        ingredientName: Value(ingredientName),
        formulationType: Value(formulationType),
        hasCuratedContent: Value(hasCuratedContent ? 'true' : 'false'),
      ),
      mode: InsertMode.insertOrReplace,
    );
    
    return id;
  }

  @override
  Future<String> addTerm({
    required String termEn,
    required String termZh,
    required String definitionEn,
    required String definitionZh,
    List<String>? synonyms,
  }) async {
    // Generate ID from term (lowercase, replace spaces with underscores)
    final id = termEn.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    
    await _db.into(_db.medicalTerms).insert(
      MedicalTermsCompanion.insert(
        id: id,
        termEn: termEn,
        termZh: termZh,
        definitionEn: definitionEn,
        definitionZh: definitionZh,
      ),
      mode: InsertMode.insertOrReplace,
    );
    
    // Add synonyms if provided
    if (synonyms != null && synonyms.isNotEmpty) {
      await _db.batch((batch) {
        for (final synonym in synonyms) {
          batch.insert(
            _db.termSynonyms,
            TermSynonymsCompanion.insert(
              termId: id,
              synonym: synonym,
            ),
          );
        }
      });
    }
    
    return id;
  }

  @override
  Future<void> close() async {
    await _db.close();
  }
}


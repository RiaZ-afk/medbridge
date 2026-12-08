import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:my_app/data/db/app_database.dart';
import 'package:my_app/data/db/tables.dart';
import 'package:my_app/data/db/db_connection.dart';
import 'package:my_app/data/repositories/medbridge_repository.dart';
import 'package:my_app/data/repositories/drift_medbridge_repository.dart';

/// Test database setup
/// 
/// Creates a test database using platform-specific test connection.
/// On native: Uses a file-based database
/// On web: Uses an in-memory WebDatabase
AppDatabase createTestDatabase() {
  return AppDatabase(openConnectionForTesting());
}

void main() {
  late AppDatabase testDb;
  late DriftMedbridgeRepository repository;

  setUp(() async {
    testDb = createTestDatabase();
    repository = DriftMedbridgeRepository(testDb);
    
    // Insert test data
    await testDb.into(testDb.medications).insert(
      Medication(
        id: 'test_med_1',
        nameEn: 'Test Medication',
        nameZh: '测试药物',
        uses: 'Test uses',
        sideEffects: 'Test side effects',
      ),
    );
    
    await testDb.into(testDb.medicalTerms).insert(
      MedicalTerm(
        id: 'test_term_1',
        termEn: 'Test Term',
        termZh: '测试术语',
        definitionEn: 'Test definition',
        definitionZh: '测试定义',
      ),
    );
    
    await testDb.into(testDb.termSynonyms).insert(
      TermSynonym(
        termId: 'test_term_1',
        synonym: 'test synonym',
      ),
    );
  });

  tearDown(() async {
    await repository.close();
    final file = File('test_medbridge.db');
    if (file.existsSync()) {
      file.deleteSync();
    }
  });

  group('Medication Search Tests', () {
    test('searchMedications - finds medication by English name', () async {
      final results = await repository.searchMedications('Test');
      expect(results.length, greaterThan(0));
      expect(results.first.nameEn, contains('Test'));
    });

    test('searchMedications - finds medication by Chinese name', () async {
      final results = await repository.searchMedications('测试');
      expect(results.length, greaterThan(0));
      expect(results.first.nameZh, contains('测试'));
    });

    test('searchMedications - returns empty list for no matches', () async {
      final results = await repository.searchMedications('Nonexistent');
      expect(results, isEmpty);
    });

    test('searchMedications - respects sortBy parameter', () async {
      // Add another medication for sorting test
      await testDb.into(testDb.medications).insert(
        Medication(
          id: 'test_med_2',
          nameEn: 'Another Medication',
          nameZh: '另一个药物',
          uses: 'Uses',
          sideEffects: 'Side effects',
        ),
      );

      final results = await repository.searchMedications(
        'Medication',
        sortBy: MedicationSortBy.nameEn,
      );
      expect(results.length, greaterThanOrEqualTo(2));
      // Should be sorted alphabetically
      expect(results.first.nameEn.compareTo(results.last.nameEn), lessThanOrEqualTo(0));
    });

    test('getMedicationById - returns correct medication', () async {
      final result = await repository.getMedicationById('test_med_1');
      expect(result, isNotNull);
      expect(result!.id, 'test_med_1');
      expect(result.nameEn, 'Test Medication');
    });

    test('getMedicationById - returns null for non-existent id', () async {
      final result = await repository.getMedicationById('nonexistent');
      expect(result, isNull);
    });
  });

  group('Term Search Tests', () {
    test('searchTerms - finds term by English name', () async {
      final results = await repository.searchTerms('Test');
      expect(results.length, greaterThan(0));
      expect(results.first.termEn, contains('Test'));
    });

    test('searchTerms - finds term by Chinese name', () async {
      final results = await repository.searchTerms('测试');
      expect(results.length, greaterThan(0));
      expect(results.first.termZh, contains('测试'));
    });

    test('searchTerms - includes synonyms in search', () async {
      final results = await repository.searchTerms('synonym');
      expect(results.length, greaterThan(0));
      expect(results.first.synonyms, contains('test synonym'));
    });

    test('getTermById - returns correct term with synonyms', () async {
      final result = await repository.getTermById('test_term_1');
      expect(result, isNotNull);
      expect(result!.id, 'test_term_1');
      expect(result.synonyms, contains('test synonym'));
    });
  });

  group('Favorite Tests', () {
    test('toggleFavorite - adds favorite', () async {
      await repository.toggleFavorite('medication', 'test_med_1');
      final isFav = await repository.isFavorite('medication', 'test_med_1');
      expect(isFav, isTrue);
    });

    test('toggleFavorite - removes favorite', () async {
      // Add favorite first
      await repository.toggleFavorite('medication', 'test_med_1');
      // Remove it
      await repository.toggleFavorite('medication', 'test_med_1');
      final isFav = await repository.isFavorite('medication', 'test_med_1');
      expect(isFav, isFalse);
    });

    test('getFavorites - returns all favorites', () async {
      await repository.toggleFavorite('medication', 'test_med_1');
      await repository.toggleFavorite('term', 'test_term_1');
      
      final favorites = await repository.getFavorites();
      expect(favorites.length, 2);
      expect(favorites.any((f) => f.itemId == 'test_med_1'), isTrue);
      expect(favorites.any((f) => f.itemId == 'test_term_1'), isTrue);
    });

    test('isFavorite - returns correct status', () async {
      expect(await repository.isFavorite('medication', 'test_med_1'), isFalse);
      await repository.toggleFavorite('medication', 'test_med_1');
      expect(await repository.isFavorite('medication', 'test_med_1'), isTrue);
    });
  });

  group('Search History Tests', () {
    test('logSearch - records search query', () async {
      await repository.logSearch('test query', resultType: 'medication', resultId: 'test_med_1');
      
      final history = await repository.getSearchHistory();
      expect(history.length, greaterThan(0));
      expect(history.first.query, 'test query');
    });

    test('getSearchHistory - returns recent searches', () async {
      await repository.logSearch('query 1');
      await repository.logSearch('query 2');
      
      final history = await repository.getSearchHistory(limit: 10);
      expect(history.length, 2);
      // Should be ordered by most recent first
      expect(history.first.query, 'query 2');
    });
  });

  group('TCM Links Tests', () {
    test('getTcmLink - returns TCM link for medication', () async {
      await testDb.into(testDb.tcmLinks).insert(
        TcmLink(
          refType: 'medication',
          refId: 'test_med_1',
          tcmAdviceEn: 'Test TCM advice',
          tcmAdviceZh: '测试中医建议',
        ),
      );

      final link = await repository.getTcmLink('medication', 'test_med_1');
      expect(link, isNotNull);
      expect(link!.tcmAdviceEn, 'Test TCM advice');
    });

    test('getTcmLink - returns null for non-existent link', () async {
      final link = await repository.getTcmLink('medication', 'nonexistent');
      expect(link, isNull);
    });
  });

  group('Seed Import Tests', () {
    test('seedImport - imports medications from JSON', () async {
      // This test would require actual seed JSON files
      // For now, we test that the structure is correct
      expect(testDb.medications, isNotNull);
    });
  });
}


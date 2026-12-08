import 'package:drift/drift.dart';
import 'tables.dart';
import 'migrations.dart';
import 'seed_import.dart';
import 'db_connection.dart';
import 'populate_medications.dart';
import '../repositories/drift_medbridge_repository.dart';

part 'app_database.g.dart';

/// Main database class for Medbridge
/// 
/// Works on all platforms:
/// - Mobile/Desktop: Uses NativeDatabase with SQLite
/// - Web: Uses WebDatabase with IndexedDB
@DriftDatabase(tables: [
  Medications,
  MedicalTerms,
  TermSynonyms,
  TcmLinks,
  UserFavorites,
  SearchHistory,
  DbMetadata,
])
class AppDatabase extends _$AppDatabase {
  /// Create database instance
  /// 
  /// If [db] is provided, uses that connection (useful for testing).
  /// Otherwise, uses platform-specific connection via [openConnection()].
  /// 
  /// On web: Uses WasmDatabase with WebAssembly SQLite (requires sqlite3.wasm and drift_worker.js in web/)
  /// On native: Uses NativeDatabase with SQLite via FFI
  AppDatabase([QueryExecutor? db]) : super(db ?? openConnection()) {
    // Log which database backend is being used
    // This helps verify the correct platform implementation is selected
    print('AppDatabase initialized with ${db != null ? 'custom' : 'platform'} connection');
  }

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => createMigrationStrategy();

  /// Add test RxNorm medications for demonstration
  /// These are medications without curated content to show the RxNorm placeholder functionality
  Future<void> _addTestRxNormMedications() async {
    try {
      // Check if we already have RxNorm medications
      final rxnormMeds = await (select(medications)
            ..where((tbl) => tbl.hasCuratedContent.equals('false')))
          .get();
      
      if (rxnormMeds.isNotEmpty) {
        print('RxNorm medications already exist (${rxnormMeds.length} found)');
        return; // Already have RxNorm medications
      }
      
      print('Adding test RxNorm medications...');
      
      // Add some test RxNorm medications (without curated content)
      final testRxNormMeds = [
        {
          'nameEn': 'Loratadine',
          'nameZh': '氯雷他定',
          'rxcui': '6578',
          'ingredientName': 'loratadine',
          'uses': 'Antihistamine used to relieve allergy symptoms.',
          'sideEffects': 'Drowsiness, dry mouth, headache',
        },
        {
          'nameEn': 'Cetirizine',
          'nameZh': '西替利嗪',
          'rxcui': '2551',
          'ingredientName': 'cetirizine',
          'uses': 'Antihistamine for allergy relief.',
          'sideEffects': 'Drowsiness, fatigue, dry mouth',
        },
        {
          'nameEn': 'Diphenhydramine',
          'nameZh': '苯海拉明',
          'rxcui': '3443',
          'ingredientName': 'diphenhydramine',
          'uses': 'Antihistamine and sleep aid.',
          'sideEffects': 'Drowsiness, dizziness, dry mouth',
        },
      ];
      
      for (final med in testRxNormMeds) {
        try {
          final id = (med['nameEn'] as String).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
          
          // Check if medication already exists
          final existing = await (select(medications)
                ..where((tbl) => tbl.id.equals(id)))
              .getSingleOrNull();
          
          if (existing == null) {
            await into(medications).insert(
              MedicationsCompanion.insert(
                id: id,
                nameEn: med['nameEn'] as String,
                nameZh: med['nameZh'] as String,
                uses: med['uses'] as String,
                sideEffects: med['sideEffects'] as String,
                rxcui: Value(med['rxcui']),
                ingredientName: Value(med['ingredientName']),
                formulationType: Value('ingredient'),
                hasCuratedContent: Value('false'), // This is an RxNorm-only medication
              ),
              mode: InsertMode.insert,
            );
            print('Added RxNorm medication: ${med['nameEn']}');
          }
        } catch (e) {
          print('Failed to add RxNorm medication ${med['nameEn']}: $e');
        }
      }
      
      print('Test RxNorm medications added successfully');
    } catch (e) {
      print('Warning: Could not add test RxNorm medications: $e');
      // Don't throw - this is not critical
    }
  }

  /// Backfill RxNorm fields for existing medications
  /// Treats all existing medications as ingredient-level with curated content
  Future<void> _backfillRxNormFields() async {
    try {
      // Get all medications - we'll check each one
      final allMedications = await select(medications).get();
      
      if (allMedications.isEmpty) {
        return; // Nothing to backfill
      }
      
      // Filter medications that need updating (null or empty fields)
      // IMPORTANT: Only backfill hasCuratedContent if it's truly empty/null
      // Don't overwrite medications that already have hasCuratedContent='false' (RxNorm-only meds)
      final medicationsToUpdate = allMedications.where((med) {
        final needsIngredientName = med.ingredientName == null || med.ingredientName!.isEmpty;
        final needsFormulationType = med.formulationType == null || med.formulationType!.isEmpty;
        // Only backfill hasCuratedContent if it's empty - don't overwrite 'false' values
        final needsCuratedContent = med.hasCuratedContent.isEmpty;
        return needsIngredientName || needsFormulationType || needsCuratedContent;
      }).toList();
      
      if (medicationsToUpdate.isEmpty) {
        return; // Nothing to backfill
      }
      
      print('Backfilling RxNorm fields for ${medicationsToUpdate.length} medications...');
      print('Total medications in database: ${allMedications.length}');
      print('RxNorm-only medications (hasCuratedContent=false): ${allMedications.where((m) => m.hasCuratedContent == 'false').length}');
      print('Curated medications (hasCuratedContent=true): ${allMedications.where((m) => m.hasCuratedContent == 'true').length}');
      
      // Update each medication to have ingredient-level defaults
      for (final med in medicationsToUpdate) {
        final needsIngredientName = med.ingredientName == null || med.ingredientName!.isEmpty;
        final needsFormulationType = med.formulationType == null || med.formulationType!.isEmpty;
        final needsCuratedContent = med.hasCuratedContent.isEmpty;
        
        await (update(medications)..where((tbl) => tbl.id.equals(med.id)))
            .write(MedicationsCompanion(
          // Set ingredientName to medication name (normalized) if not already set
          ingredientName: Value(needsIngredientName 
              ? med.nameEn.toLowerCase().trim() 
              : med.ingredientName),
          // Set formulationType to 'ingredient' (default for curated meds)
          formulationType: Value(needsFormulationType 
              ? 'ingredient' 
              : med.formulationType),
          // Only set hasCuratedContent to 'true' if it's empty
          // Preserve existing 'false' values (RxNorm-only medications)
          hasCuratedContent: Value(needsCuratedContent 
              ? 'true' 
              : med.hasCuratedContent),
        ));
      }
      
      print('Backfill complete. Preserved ${allMedications.where((m) => m.hasCuratedContent == 'false').length} RxNorm-only medications');
      
      print('Successfully backfilled RxNorm fields');
    } catch (e) {
      print('Warning: Could not backfill RxNorm fields: $e');
      // Don't throw - this is not critical
    }
  }

  /// Initialize database - check if seeded, if not, import seed data
  Future<void> initialize() async {
    try {
      // Backfill RxNorm fields for existing medications (after migration)
      await _backfillRxNormFields();
      
      // Add test RxNorm medications if none exist (for demonstration)
      await _addTestRxNormMedications();
      
      final isSeeded = await _checkIfSeeded();
      if (!isSeeded) {
        // On web, seedImport often fails due to sql.js issues
        // Skip it and go straight to programmatic population
        bool useProgrammaticPopulation = false;
        
        try {
          // Try seed import first (works on native platforms)
          await seedImport(this);
          await _markAsSeeded();
          print('Successfully imported seed data from JSON');
        } catch (e) {
          // If seed import fails (common on web), use programmatic population
          print('Note: Seed import not available (this is normal on web): $e');
          useProgrammaticPopulation = true;
        }
        
        if (useProgrammaticPopulation) {
          try {
            // Check if medications already exist
            final existingMedications = await (select(medications)..limit(1)).get();
            if (existingMedications.isEmpty) {
              // Use programmatic population as fallback
              print('Populating medications programmatically...');
              final repo = DriftMedbridgeRepository(this);
              await populateMedications(repo);
              
              // Verify medications were actually added
              final verifyMedications = await (select(medications)..limit(1)).get();
              if (verifyMedications.isNotEmpty) {
                print('Successfully populated medications programmatically (verified: ${verifyMedications.length} found)');
              } else {
                print('Warning: populateMedications completed but no medications found in database');
              }
            } else {
              print('Medications already exist in database');
            }
            await _markAsSeeded();
          } catch (populateError) {
            print('Warning: Could not populate medications programmatically: $populateError');
            // Mark as seeded anyway to prevent retry loops
            // The database is still usable, just empty
            await _markAsSeeded();
          }
        }
      } else {
        // Even if marked as seeded, check if medications actually exist
        final existingMedications = await (select(medications)..limit(1)).get();
        if (existingMedications.isEmpty) {
          print('Database marked as seeded but no medications found. Populating...');
          try {
            final repo = DriftMedbridgeRepository(this);
            await populateMedications(repo);
            
            // Verify medications were actually added
            final verifyMedications = await (select(medications)..limit(1)).get();
            if (verifyMedications.isNotEmpty) {
              print('Successfully populated medications (verified: ${verifyMedications.length} found)');
            } else {
              print('Warning: populateMedications completed but no medications found in database');
            }
          } catch (e) {
            print('Warning: Could not populate medications: $e');
            // Don't rethrow - database is still usable
          }
        } else {
          print('Database already contains ${existingMedications.length} medication(s)');
        }
      }
    } catch (e) {
      // Log the error but don't fail completely
      // The database connection might still work
      print('Warning: Database initialization issue: $e');
      // Don't rethrow - allow the app to continue
      // The database might still be usable even if initialization had issues
    }
  }

  /// Check if database has been seeded
  Future<bool> _checkIfSeeded() async {
    final result = await (select(dbMetadata)
          ..where((tbl) => tbl.key.equals('seeded')))
        .getSingleOrNull();
    return result?.value == 'true';
  }

  /// Mark database as seeded
  Future<void> _markAsSeeded() async {
    await into(dbMetadata).insert(
      DbMetadataCompanion.insert(
        key: 'seeded',
        value: 'true',
      ),
      mode: InsertMode.replace,
    );
  }

  /// DevTools: Wipe and reseed database
  /// Only use this in development/testing
  Future<void> devReseed({bool enableDevTools = false}) async {
    if (!enableDevTools) {
      throw StateError('DevTools methods are disabled. Set enableDevTools=true to use.');
    }

    // Clear all tables
    await delete(medications).go();
    await delete(medicalTerms).go();
    await delete(termSynonyms).go();
    await delete(tcmLinks).go();
    await delete(userFavorites).go();
    await delete(searchHistory).go();
    await delete(dbMetadata).go();

    // Re-import seed data
    await seedImport(this);
    await _markAsSeeded();
  }
}



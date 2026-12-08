import 'package:drift/drift.dart';

/// Create migration strategy for database versioning
MigrationStrategy createMigrationStrategy() {
  return MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      // Create indexes for faster search
      await _createIndexes(m);
    },
    onUpgrade: (Migrator m, int from, int to) async {
      final db = m.database;
      
      // Migration from version 1 to 2: Add Chinese translation columns
      if (from < 2) {
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN uses_zh TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN how_it_works_zh TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN side_effects_zh TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN interesting_fact_zh TEXT',
        );
      }
      
      // Migration from version 2 to 3: Add RxNorm metadata columns
      if (from < 3) {
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN rxcui TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN ingredient_name TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN formulation_type TEXT',
        );
        await db.customStatement(
          'ALTER TABLE medications ADD COLUMN has_curated_content TEXT DEFAULT \'true\'',
        );
      }
    },
    // TODO: Consider adding FTS5 virtual tables for full-text search
    // This would require additional setup in the database schema
    // Example: await m.database.customStatement('CREATE VIRTUAL TABLE medications_fts USING fts5(name_en, name_zh, content=medications)');
  );
}

/// Create indexes for faster search performance
Future<void> _createIndexes(Migrator m) async {
  final db = m.database;
  
  // Indexes for medications table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_medications_name_en ON medications(name_en)',
  );
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_medications_name_zh ON medications(name_zh)',
  );
  
  // Indexes for medical_terms table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_medical_terms_term_en ON medical_terms(term_en)',
  );
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_medical_terms_term_zh ON medical_terms(term_zh)',
  );
  
  // Indexes for term_synonyms table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_term_synonyms_term_id ON term_synonyms(term_id)',
  );
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_term_synonyms_synonym ON term_synonyms(synonym)',
  );
  
  // Indexes for user_favorites table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_user_favorites_item_type_id ON user_favorites(item_type, item_id)',
  );
  
  // Indexes for search_history table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_search_history_searched_at ON search_history(searched_at DESC)',
  );
  
  // Indexes for tcm_links table
  await db.customStatement(
    'CREATE INDEX IF NOT EXISTS idx_tcm_links_ref_type_id ON tcm_links(ref_type, ref_id)',
  );
}


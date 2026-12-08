import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';
import 'app_database.dart';

/// Import seed data from JSON assets
/// This runs in a single transaction for performance
/// Uses batch inserts for better performance
Future<void> seedImport(AppDatabase db) async {
  // Run in transaction for atomicity and performance
  await db.transaction(() async {
    // Import all data types
    await Future.wait([
      _importMedications(db),
      _importMedicalTerms(db),
      _importTermSynonyms(db),
      _importTcmLinks(db),
    ]);
  });
}

/// Import medications from JSON
Future<void> _importMedications(AppDatabase db) async {
  try {
    final jsonString =
        await rootBundle.loadString('assets/seed/medications.json');
    final List<dynamic> medications = json.decode(jsonString);

    await db.batch((batch) {
      for (final med in medications) {
        final nameEn = med['name_en'] as String;
        batch.insert(
          db.medications,
          MedicationsCompanion.insert(
            id: med['id'] as String,
            nameEn: nameEn,
            nameZh: med['name_zh'] as String,
            // Nullable columns use Value() so we can omit them when null
            formula: Value(med['formula'] as String?),
            uses: med['uses'] as String,
            usesZh: Value(med['uses_zh'] as String?),
            howItWorks: Value(med['how_it_works'] as String?),
            howItWorksZh: Value(med['how_it_works_zh'] as String?),
            sideEffects: med['side_effects'] as String,
            sideEffectsZh: Value(med['side_effects_zh'] as String?),
            interestingFact: Value(med['interesting_fact'] as String?),
            interestingFactZh: Value(med['interesting_fact_zh'] as String?),
            // RxNorm defaults: treat JSON-imported meds as ingredient-level with curated content
            // Can be overridden in JSON if needed
            ingredientName: Value(med['ingredient_name'] as String? ?? nameEn.toLowerCase().trim()),
            formulationType: Value(med['formulation_type'] as String? ?? 'ingredient'),
            hasCuratedContent: Value(med['has_curated_content'] as String? ?? 'true'),
            rxcui: Value(med['rxcui'] as String?),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  } catch (e) {
    throw Exception('Failed to import medications: $e');
  }
}

/// Import medical terms from JSON
Future<void> _importMedicalTerms(AppDatabase db) async {
  try {
    final jsonString =
        await rootBundle.loadString('assets/seed/medical_terms.json');
    final List<dynamic> terms = json.decode(jsonString);

    await db.batch((batch) {
      for (final term in terms) {
        batch.insert(
          db.medicalTerms,
          MedicalTermsCompanion.insert(
            id: term['id'] as String,
            termEn: term['term_en'] as String,
            termZh: term['term_zh'] as String,
            definitionEn: term['definition_en'] as String,
            definitionZh: term['definition_zh'] as String,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  } catch (e) {
    throw Exception('Failed to import medical terms: $e');
  }
}

/// Import term synonyms from JSON
Future<void> _importTermSynonyms(AppDatabase db) async {
  try {
    final jsonString =
        await rootBundle.loadString('assets/seed/term_synonyms.json');
    final List<dynamic> synonyms = json.decode(jsonString);

    await db.batch((batch) {
      for (final syn in synonyms) {
        batch.insert(
          db.termSynonyms,
          TermSynonymsCompanion.insert(
            // id is auto-increment, so we do NOT provide it
            termId: syn['term_id'] as String,
            synonym: syn['synonym'] as String,
          ),
        );
      }
    });
  } catch (e) {
    throw Exception('Failed to import term synonyms: $e');
  }
}

/// Import TCM links from JSON
Future<void> _importTcmLinks(AppDatabase db) async {
  try {
    final jsonString =
        await rootBundle.loadString('assets/seed/tcm_links.json');
    final List<dynamic> links = json.decode(jsonString);

    await db.batch((batch) {
      for (final link in links) {
        batch.insert(
          db.tcmLinks,
          TcmLinksCompanion.insert(
            // id is auto-increment, so we do NOT provide it
            refType: link['ref_type'] as String,
            refId: link['ref_id'] as String,
            tcmAdviceZh: Value(link['tcm_advice_zh'] as String?),
            tcmAdviceEn: Value(link['tcm_advice_en'] as String?),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  } catch (e) {
    throw Exception('Failed to import TCM links: $e');
  }
}


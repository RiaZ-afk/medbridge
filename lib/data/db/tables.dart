import 'package:drift/drift.dart';

/// Database Tables
/// 
/// Design Principle: Store structured, searchable, text-based knowledge in the database.
/// Store heavy content (audio, video, images) elsewhere and link to them via URL/path columns.
/// See DATABASE_DESIGN_PATTERNS.md for detailed guidance.

/// Medications table
class Medications extends Table {
  TextColumn get id => text()();
  TextColumn get nameEn => text().named('name_en')();
  TextColumn get nameZh => text().named('name_zh')();
  TextColumn get formula => text().nullable()();
  TextColumn get uses => text()();
  TextColumn get usesZh => text().named('uses_zh').nullable()();
  TextColumn get howItWorks => text().named('how_it_works').nullable()();
  TextColumn get howItWorksZh => text().named('how_it_works_zh').nullable()();
  TextColumn get sideEffects => text().named('side_effects')();
  TextColumn get sideEffectsZh => text().named('side_effects_zh').nullable()();
  TextColumn get interestingFact => text().named('interesting_fact').nullable()();
  TextColumn get interestingFactZh => text().named('interesting_fact_zh').nullable()();
  // RxNorm metadata fields
  TextColumn get rxcui => text().named('rxcui').nullable()(); // RxNorm concept unique identifier
  TextColumn get ingredientName => text().named('ingredient_name').nullable()(); // Normalized ingredient name for grouping
  TextColumn get formulationType => text().named('formulation_type').nullable()(); // 'ingredient', 'formulation', 'combination'
  TextColumn get hasCuratedContent => text().named('has_curated_content').withDefault(const Constant('true'))(); // 'true' or 'false' - whether this has curated Medbridge content
  DateTimeColumn get createdAt => dateTime().named('created_at').withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().named('updated_at').withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Medical terms table (English/Chinese)
class MedicalTerms extends Table {
  TextColumn get id => text()();
  TextColumn get termEn => text().named('term_en')();
  TextColumn get termZh => text().named('term_zh')();
  TextColumn get definitionEn => text().named('definition_en')();
  TextColumn get definitionZh => text().named('definition_zh')();
  DateTimeColumn get createdAt => dateTime().named('created_at').withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().named('updated_at').withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Term synonyms table
class TermSynonyms extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get termId => text().named('term_id').references(MedicalTerms, #id)();
  TextColumn get synonym => text()();
  DateTimeColumn get createdAt => dateTime().named('created_at').withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {termId, synonym},
  ];
}

/// TCM links table (optional mapping between terms/meds and TCM suggestions)
class TcmLinks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get refType => text().named('ref_type')(); // 'term' or 'medication'
  TextColumn get refId => text().named('ref_id')();
  TextColumn get tcmAdviceZh => text().named('tcm_advice_zh').nullable()();
  TextColumn get tcmAdviceEn => text().named('tcm_advice_en').nullable()();
  DateTimeColumn get createdAt => dateTime().named('created_at').withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {refType, refId},
  ];
}

/// User favorites table
class UserFavorites extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get itemType => text().named('item_type')(); // 'medication' or 'term'
  TextColumn get itemId => text().named('item_id')();
  DateTimeColumn get createdAt => dateTime().named('created_at').withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {itemType, itemId},
  ];
}

/// Search history table
class SearchHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get query => text()();
  TextColumn get resultType => text().named('result_type').nullable()(); // 'medication', 'term', or null
  TextColumn get resultId => text().named('result_id').nullable()();
  DateTimeColumn get searchedAt => dateTime().named('searched_at').withDefault(currentDateAndTime)();
}

/// Database metadata table for tracking seed status
class DbMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().named('updated_at').withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {key};
}


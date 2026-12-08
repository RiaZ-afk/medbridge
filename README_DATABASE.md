# Medbridge Database Implementation

This document provides instructions for using the Drift database in the Medbridge app.

> **Design Principle**: Store structured, searchable, text-based knowledge in the database. Store heavy content (audio, video, images) elsewhere and link to them. See [DATABASE_DESIGN_PATTERNS.md](./DATABASE_DESIGN_PATTERNS.md) for detailed guidance on this pattern.

## Cross-Platform Architecture

The Medbridge database uses **Drift** with platform-specific backends:

- **Native Platforms** (Android, iOS, Windows, macOS, Linux): 
  - Uses `NativeDatabase` with SQLite via FFI
  - File-based storage in app documents directory
  - Full SQLite features and performance

- **Web** (Chrome, Firefox, Safari):
  - Uses `WebDatabase` with IndexedDB
  - Browser-based persistent storage
  - No FFI dependencies (prevents "Type 'ffi.Pointer' not found" errors)

The platform selection is handled automatically via Dart's conditional imports in `db_connection.dart`.

## Setup Instructions

### 1. Install Dependencies

Run the following command to install all required packages:

```bash
flutter pub get
```

### 2. Generate Database Code

Drift requires code generation to create the database implementation. Run:

```bash
flutter pub run build_runner build
```

For continuous code generation during development:

```bash
flutter pub run build_runner watch
```

### 3. Initialize Database in App

In your `main.dart` or app initialization code, initialize the database:

```dart
import 'package:my_app/data/db/app_database.dart';
import 'package:my_app/data/repositories/drift_medbridge_repository.dart';

// In your app initialization
final database = AppDatabase();
await database.initialize(); // This will seed the database on first run

final repository = DriftMedbridgeRepository(database);
```

## Using the Repository in UI

### Example: Search Medications

```dart
// In your widget
final repository = DriftMedbridgeRepository(database);

// Search medications
final results = await repository.searchMedications(
  'aspirin',
  sortBy: MedicationSortBy.nameEn,
);

// Display results
for (final med in results) {
  print('${med.nameEn} (${med.nameZh})');
  print('Uses: ${med.uses}');
  print('Side Effects: ${med.sideEffects}');
  print('Favorite: ${med.isFavorite}');
}
```

### Example: Search Medical Terms

```dart
final results = await repository.searchTerms('asthma');

for (final term in results) {
  print('${term.termEn} (${term.termZh})');
  print('Definition: ${term.definitionEn}');
  print('Synonyms: ${term.synonyms.join(", ")}');
}
```

### Example: Toggle Favorite

```dart
// Add to favorites
await repository.toggleFavorite('medication', 'aspirin');

// Check if favorite
final isFav = await repository.isFavorite('medication', 'aspirin');

// Get all favorites
final favorites = await repository.getFavorites();
```

### Example: Log Search History

```dart
await repository.logSearch(
  'aspirin',
  resultType: 'medication',
  resultId: 'aspirin',
);

// Get search history
final history = await repository.getSearchHistory(limit: 10);
```

### Example: Get TCM Link

```dart
final tcmLink = await repository.getTcmLink('medication', 'aspirin');
if (tcmLink != null) {
  print('TCM Advice: ${tcmLink.tcmAdviceEn}');
}
```

## Database Location

The database storage location depends on the platform:

- **Native Platforms**: 
  - **Path**: `getApplicationDocumentsDirectory()/medbridge.sqlite`
  - Persists across app restarts
  - File-based SQLite database

- **Web**:
  - **Storage**: Browser IndexedDB
  - **Database Name**: `medbridge`
  - View in browser DevTools: Application → Storage → IndexedDB → medbridge
  - Persists across browser sessions (unless cleared)

## Seed Data

Seed data is automatically imported on first app launch from:
- `assets/seed/medications.json`
- `assets/seed/medical_terms.json`
- `assets/seed/term_synonyms.json`
- `assets/seed/tcm_links.json`

## DevTools: Reseed Database

To wipe and reseed the database (development only):

```dart
await database.devReseed(enableDevTools: true);
```

**Warning**: Only use this in development/testing. Set `enableDevTools: true` to enable.

## Running Tests

Run the repository tests:

```bash
flutter test test/medbridge_repository_test.dart
```

## Database Schema

### Tables

1. **medications** - Medication information (English/Chinese)
2. **medical_terms** - Medical terminology (English/Chinese)
3. **term_synonyms** - Synonyms for medical terms
4. **tcm_links** - TCM advice links for medications/terms
5. **user_favorites** - User's favorite medications/terms
6. **search_history** - Search query history
7. **db_metadata** - Database metadata (seed status, etc.)

### Indexes

Indexes are automatically created for:
- `medications.name_en`, `medications.name_zh`
- `medical_terms.term_en`, `medical_terms.term_zh`
- `term_synonyms.term_id`, `term_synonyms.synonym`
- `user_favorites(item_type, item_id)`
- `search_history.searched_at`
- `tcm_links(ref_type, ref_id)`

## Platform-Specific Considerations

### Conditional Imports

The database connection uses Dart's conditional imports to select the correct backend:

```dart
// db_connection.dart
import 'db_connection_stub.dart'
    if (dart.library.io) 'db_connection_io.dart'
    if (dart.library.html) 'db_connection_web.dart';
```

- `dart.library.io`: Available on native platforms → uses `NativeDatabase`
- `dart.library.html`: Available on web → uses `WebDatabase`
- Stub: Fallback (should never be used)

### Web-Specific Notes

- **No FFI**: Web builds do not use `dart:ffi` or `sqlite3_flutter_libs`
- **IndexedDB**: Data is stored in the browser's IndexedDB
- **DevTools**: Use browser DevTools to inspect database contents
- **Storage Limits**: Subject to browser storage quotas (typically 5-10MB)

### Native-Specific Notes

- **SQLite**: Full SQLite database with all features
- **File System**: Direct file access for database file
- **Performance**: Optimal performance with indexes

## Running on Different Platforms

### Mobile/Desktop
```bash
flutter run
# Database uses NativeDatabase with SQLite
```

### Web
```bash
flutter run -d chrome
# Database uses WebDatabase with IndexedDB
# No FFI errors will occur
```

## Future Enhancements (TODOs)

1. **FTS5 Full-Text Search**: Consider adding FTS5 virtual tables for advanced search (native only; web may need alternative)
2. **Embedding API Integration**: Replace mock embeddings in TCM service with real API calls
3. **LLM Integration**: Implement `LlmTcmExplainService` with actual LLM API

## Notes

- The database uses Drift's code generation - always run `build_runner` after schema changes
- Seed import happens automatically on first run (works on all platforms)
- All repository methods are async and should be awaited
- The repository pattern allows easy swapping of implementations if needed
- **Cross-platform**: The same repository API works identically on all platforms


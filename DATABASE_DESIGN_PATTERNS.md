# Database Design Patterns

## Core Principle: Text in Database, Media Elsewhere

**Store structured, searchable, text-based knowledge in the database. Store heavy content (audio, video, images) elsewhere and link to them.**

This design pattern ensures:
- **Fast database performance** - Database remains lightweight and fast
- **Efficient search** - Full-text search works on structured text data
- **Scalability** - Media files don't bloat the database
- **Platform compatibility** - Works across web, mobile, and desktop
- **Cost optimization** - Database storage is optimized for text, media stored in cost-effective storage solutions

## Current Implementation

The Medbridge database currently follows this pattern:

### ✅ Text Data Stored in Database

All tables store only **text-based, searchable content**:

- **medications** table: Names, descriptions, uses, side effects (English/Chinese text)
- **medical_terms** table: Terms, definitions (English/Chinese text)
- **term_synonyms** table: Synonym mappings (text)
- **tcm_links** table: TCM advice and recommendations (text)
- **search_history** table: Search queries and results (text)
- **user_favorites** table: User preference metadata (text IDs)

### ✅ No Binary/Media in Database

- No `BLOB` columns for images, audio, or video
- No embedded file data
- All media references use URLs or file paths (when needed)

## Adding Media Support

When you need to add media content (images, audio, video) to your application:

### Step 1: Add URL/Path Columns to Tables

Instead of storing binary data, add nullable text columns for media URLs:

```dart
// Example: Adding media support to medications table
class Medications extends Table {
  // ... existing columns ...
  
  // Media URLs - stored as text, files stored elsewhere
  TextColumn get imageUrl => text().named('image_url').nullable()();
  TextColumn get audioUrl => text().named('audio_url').nullable()();
  TextColumn get videoUrl => text().named('video_url').nullable()();
  
  // Alternative: Single JSON column for multiple media types
  TextColumn get mediaUrls => text().named('media_urls').nullable()(); // JSON: {"image": "...", "audio": "...", "video": "..."}
}
```

### Step 2: Choose Media Storage Location

Select an appropriate storage solution based on your needs:

#### Option A: Cloud Storage (Recommended for Production)

**Use cases**: Production apps, multi-user content, CDN benefits

**Services**:
- **Firebase Storage** - Integrated with Firebase, good for Flutter apps
- **AWS S3** - Scalable, reliable, industry standard
- **Cloudinary** - Image/video optimization, transformations
- **Google Cloud Storage** - Part of Google Cloud Platform
- **Azure Blob Storage** - Microsoft Azure solution

**Example with Firebase Storage**:
```dart
// Store file in Firebase Storage
final ref = FirebaseStorage.instance.ref().child('medications/$medicationId/image.jpg');
await ref.putFile(imageFile);
final imageUrl = await ref.getDownloadURL();

// Store URL in database
await database.update(
  database.medications,
  MedicationsCompanion(
    id: Value(medicationId),
    imageUrl: Value(imageUrl),
  ),
);
```

#### Option B: Local File System (For Development/Single-User)

**Use cases**: Development, local-only apps, offline-first scenarios

**Implementation**:
```dart
import 'package:path_provider/path_provider.dart';
import 'dart:io';

// Store file locally
final appDir = await getApplicationDocumentsDirectory();
final mediaDir = Directory('${appDir.path}/media/medications');
await mediaDir.create(recursive: true);

final imageFile = File('${mediaDir.path}/$medicationId.jpg');
await imageFile.writeAsBytes(imageBytes);

// Store relative path in database
final imagePath = 'media/medications/$medicationId.jpg';
await database.update(
  database.medications,
  MedicationsCompanion(
    id: Value(medicationId),
    imageUrl: Value(imagePath),
  ),
);

// Load file when needed
final fullPath = '${appDir.path}/$imagePath';
final file = File(fullPath);
```

#### Option C: Remote URLs (For External Content)

**Use cases**: Linking to existing content, external resources

**Implementation**:
```dart
// Simply store the external URL
await database.update(
  database.medications,
  MedicationsCompanion(
    id: Value(medicationId),
    imageUrl: Value('https://example.com/images/aspirin.jpg'),
  ),
);
```

### Step 3: Update Repository Interface

Add methods to your repository for media operations:

```dart
// lib/data/repositories/medbridge_repository.dart
abstract class MedbridgeRepository {
  // ... existing methods ...
  
  /// Get media URL for a medication
  Future<String?> getMedicationImageUrl(String medicationId);
  
  /// Update medication media URLs
  Future<void> updateMedicationMedia({
    required String medicationId,
    String? imageUrl,
    String? audioUrl,
    String? videoUrl,
  });
}
```

### Step 4: Update Repository Implementation

Implement media URL retrieval:

```dart
// lib/data/repositories/drift_medbridge_repository.dart
@override
Future<String?> getMedicationImageUrl(String medicationId) async {
  final med = await (_db.select(_db.medications)
        ..where((tbl) => tbl.id.equals(medicationId)))
      .getSingleOrNull();
  return med?.imageUrl;
}

@override
Future<void> updateMedicationMedia({
  required String medicationId,
  String? imageUrl,
  String? audioUrl,
  String? videoUrl,
}) async {
  await (_db.update(_db.medications)
        ..where((tbl) => tbl.id.equals(medicationId)))
      .write(MedicationsCompanion(
    imageUrl: Value(imageUrl),
    audioUrl: Value(audioUrl),
    videoUrl: Value(videoUrl),
  ));
}
```

### Step 5: Update Models

Update your data models to include media URLs:

```dart
// lib/data/repositories/medbridge_repository.dart
class MedicationResult {
  final String id;
  final String nameEn;
  final String nameZh;
  // ... existing fields ...
  
  // Media URLs
  final String? imageUrl;
  final String? audioUrl;
  final String? videoUrl;
  
  MedicationResult({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    // ... existing parameters ...
    this.imageUrl,
    this.audioUrl,
    this.videoUrl,
  });
}
```

## Best Practices

### 1. Use Nullable Columns

Media URLs should be nullable - not all items will have media:

```dart
TextColumn get imageUrl => text().named('image_url').nullable()();
```

### 2. Use Consistent URL Formats

- **Cloud Storage**: Use full HTTPS URLs
- **Local Files**: Use relative paths or absolute paths consistently
- **External URLs**: Store as-is

### 3. Handle URL Resolution

Create a helper service to resolve URLs appropriately:

```dart
// lib/services/media_service.dart
class MediaService {
  static String? resolveUrl(String? url) {
    if (url == null) return null;
    
    // If it's a full URL, return as-is
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    
    // If it's a relative path, resolve to local file
    // Implementation depends on your storage strategy
    return url;
  }
  
  static Future<File?> getLocalFile(String? path) async {
    if (path == null) return null;
    if (path.startsWith('http')) return null; // Remote URL
    
    final appDir = await getApplicationDocumentsDirectory();
    return File('${appDir.path}/$path');
  }
}
```

### 4. Migration Strategy

When adding media URL columns to existing tables:

```dart
// lib/data/db/migrations.dart
@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (Migrator m) async {
    await m.createAll();
  },
  onUpgrade: (Migrator m, int from, int to) async {
    if (from < 3) {
      // Add media URL columns
      await m.addColumn(database.medications, database.medications.imageUrl);
      await m.addColumn(database.medications, database.medications.audioUrl);
      await m.addColumn(database.medications, database.medications.videoUrl);
    }
  },
);
```

### 5. Cache Media Files (Optional)

For offline support, consider caching media files:

```dart
// lib/services/media_cache.dart
class MediaCacheService {
  final Directory _cacheDir;
  
  Future<String> cacheMedia(String url) async {
    final fileName = url.split('/').last;
    final cachedFile = File('${_cacheDir.path}/$fileName');
    
    if (await cachedFile.exists()) {
      return cachedFile.path;
    }
    
    // Download and cache
    final response = await http.get(Uri.parse(url));
    await cachedFile.writeAsBytes(response.bodyBytes);
    
    return cachedFile.path;
  }
}
```

## Example: Adding Image Support to Medications

### 1. Update Table Schema

```dart
// lib/data/db/tables.dart
class Medications extends Table {
  // ... existing columns ...
  TextColumn get imageUrl => text().named('image_url').nullable()();
}
```

### 2. Run Migration

```dart
// lib/data/db/migrations.dart
// Add migration step to add imageUrl column
```

### 3. Regenerate Database Code

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

### 4. Update Repository

```dart
// Add imageUrl to MedicationResult mapping
return MedicationResult(
  id: med.id,
  nameEn: med.nameEn,
  nameZh: med.nameZh,
  // ... other fields ...
  imageUrl: med.imageUrl,
);
```

### 5. Use in UI

```dart
// In your widget
final medication = await repository.getMedicationById(id);
if (medication?.imageUrl != null) {
  return Image.network(medication!.imageUrl!);
} else {
  return Icon(Icons.medication);
}
```

## Storage Size Considerations

### Database Storage (Text)
- **Typical size**: KB to MB
- **Optimized for**: Fast queries, indexing, search
- **Cost**: Database storage costs

### Media Storage (Files)
- **Typical size**: MB to GB
- **Optimized for**: Bandwidth, CDN, caching
- **Cost**: Object storage (often cheaper per GB)

### Example Sizes
- **Text entry**: ~1-10 KB
- **Image**: ~100 KB - 5 MB
- **Audio**: ~1-10 MB per minute
- **Video**: ~10-100 MB per minute

Storing 1000 medications:
- **Text only**: ~1-10 MB in database
- **With images**: ~100-5000 MB if stored in database ❌
- **With images (URLs)**: ~1-10 MB in database + URLs ✅

## Summary

✅ **DO**:
- Store text, structured data, searchable content in database
- Store media file URLs/paths in database (as text)
- Store actual media files in cloud storage or local file system
- Use nullable columns for optional media
- Use full URLs for cloud storage
- Use relative paths for local files

❌ **DON'T**:
- Store binary data (BLOB) in database
- Embed base64-encoded images in database
- Store large files directly in database tables
- Mix storage strategies inconsistently

This pattern ensures your database remains fast, searchable, and scalable while properly handling media content.


import 'package:drift/drift.dart';

/// Stub implementation - should never be used
/// This file exists only to satisfy the conditional import
QueryExecutor openConnection() {
  throw UnsupportedError(
    'Database connection not available on this platform. '
    'This is a stub file and should not be used.',
  );
}

QueryExecutor openConnectionForTesting([String? name]) {
  throw UnsupportedError(
    'Test database connection not available on this platform. '
    'This is a stub file and should not be used.',
  );
}


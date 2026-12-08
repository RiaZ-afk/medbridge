// Conditional import: use IO connection for native platforms, web connection for web
// This exports the platform-specific implementations of openConnection() and openConnectionForTesting()
export 'db_connection_stub.dart'
    if (dart.library.io) 'db_connection_io.dart'
    if (dart.library.html) 'db_connection_web.dart';


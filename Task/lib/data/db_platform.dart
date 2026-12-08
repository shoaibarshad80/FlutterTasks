// Chooses the right platform implementation at compile time:
//   VM (Android/iOS/desktop) -> db_platform_io.dart (dart:io + SQLite FFI)
//   web                      -> db_platform_stub.dart (no dart:io)
export 'db_platform_stub.dart' if (dart.library.io) 'db_platform_io.dart';

// Chooses the right web/desktop factory hook at compile time:
//   web -> db_web_impl.dart (sqflite_common_ffi_web)
//   VM  -> db_web_stub.dart (no-op)
export 'db_web_stub.dart' if (dart.library.html) 'db_web_impl.dart';

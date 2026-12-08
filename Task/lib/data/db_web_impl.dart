// Web-only: switches sqflite to the wasm/IndexedDB implementation
// (sqflite_common_ffi_web). Only compiled for web by `db_web.dart`.
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWeb;

void initWebFactory() {
  databaseFactory = databaseFactoryFfiWeb;
}

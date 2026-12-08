// Desktop-specific bits (dart:io + SQLite FFI) — this file is only compiled
// on VM targets (Android/iOS/desktop). The router `db_platform.dart` swaps in
// `db_platform_stub.dart` on web.
import 'dart:io' show Platform;

import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

/// True on Windows/Linux (where SQLite needs the FFI factory).
bool get isDesktop => Platform.isWindows || Platform.isLinux;

/// Switches sqflite to the SQLite FFI implementation for desktop platforms.
void initDesktopFactory() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}

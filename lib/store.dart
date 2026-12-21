import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/models.dart';
import 'package:path_provider/path_provider.dart';

class StoreException implements Exception {
  const StoreException(this.code);

  /// Stable code; UI localizes. Never includes file contents.
  final String code;
}

abstract class RunStore {
  Future<List<MigrationRun>> load();
  Future<void> save(List<MigrationRun> runs);
  Future<void> savePlaybookCard(Map<String, Object> card);
  Future<List<Map<String, Object>>> loadPlaybookOutbox();
  Future<void> replacePlaybookOutbox(List<Map<String, Object>> cards);
}

class MemoryStore implements RunStore {
  MemoryStore([List<MigrationRun>? runs])
      : runs = List<MigrationRun>.of(runs ?? const []);

  List<MigrationRun> runs;
  final List<Map<String, Object>> cards = [];

  @override
  Future<List<MigrationRun>> load() async => List<MigrationRun>.of(runs);

  @override
  Future<void> save(List<MigrationRun> next) async {
    runs = List<MigrationRun>.of(next);
  }

  @override
  Future<void> savePlaybookCard(Map<String, Object> card) async {
    cards.removeWhere(
      (existing) =>
          existing['host'] == card['host'] && existing['path'] == card['path'],
    );
    cards.add(card);
  }

  @override
  Future<List<Map<String, Object>>> loadPlaybookOutbox() async =>
      List<Map<String, Object>>.of(cards);

  @override
  Future<void> replacePlaybookOutbox(List<Map<String, Object>> next) async {
    cards
      ..clear()
      ..addAll(next);
  }
}

/// Cached Application Support path from [prepareIveMovedDataDir].
String? _preparedSupportDir;

/// Last prepared Apple/Android support path. Tests only.
String? get preparedIveMovedSupportDir => _preparedSupportDir;

/// Join a file onto the app data folder with the host separator.
///
/// A hardcoded `\` is a directory separator on Windows and a literal filename
/// character on iPad, Mac, and Android.
File iveMovedDataFile(Directory folder, String name) =>
    File('${folder.path}${Platform.pathSeparator}$name');

Future<String?> _readPreparedDir(Future<String> Function() getter) async {
  try {
    final path = (await getter()).trim();
    return path.isEmpty ? null : path;
  } catch (_) {
    return null;
  }
}

/// Resolve the platform data folder before the first store read.
///
/// Windows keeps `%APPDATA%\IveMoved`. Apple and Android use Application
/// Support, which is inside the app sandbox. If that call fails, Documents is
/// tried next. Apple can still fall back to HOME. Call from [main] after
/// `WidgetsFlutterBinding.ensureInitialized`.
Future<void> prepareIveMovedDataDir({
  Future<String> Function()? supportDir,
  Future<String> Function()? documentsDir,
}) async {
  // Production Windows keeps APPDATA and never asks path_provider.
  // Tests may still inject getters on this PC.
  if (Platform.isWindows && supportDir == null && documentsDir == null) {
    return;
  }
  final support = supportDir ??
      () async => (await getApplicationSupportDirectory()).path;
  final documents = documentsDir ??
      () async => (await getApplicationDocumentsDirectory()).path;
  _preparedSupportDir =
      await _readPreparedDir(support) ?? await _readPreparedDir(documents);
}

/// Pure path choice so tests can prove iPad / Mac / Android never use APPDATA.
String defaultIveMovedDataPath({
  required String operatingSystem,
  required Map<String, String> environment,
  String? supportDir,
}) {
  final override = environment['IM_STORE_DIR']?.trim();
  if (override != null && override.isNotEmpty) return override;

  final sep = operatingSystem == 'windows' ? r'\' : '/';
  if (operatingSystem == 'windows') {
    final appData = environment['APPDATA']?.trim() ?? '';
    if (appData.isEmpty) {
      throw const StoreException('no_data_dir');
    }
    return '$appData${sep}IveMoved';
  }

  final support = supportDir?.trim() ?? '';
  if (support.isNotEmpty) {
    return '$support${sep}IveMoved';
  }

  if (operatingSystem == 'macos' || operatingSystem == 'ios') {
    final home = environment['HOME']?.trim() ?? '';
    if (home.isEmpty) {
      throw const StoreException('no_data_dir');
    }
    return '$home${sep}Library${sep}Application Support${sep}IveMoved';
  }

  throw const StoreException('no_data_dir');
}

/// App data folder. Override with [directory] or `IM_STORE_DIR` for Store
/// screenshots / isolated QA so the real profile is never opened.
Directory resolveIveMovedDataDir([Directory? override]) {
  if (override != null) return override;
  return Directory(
    defaultIveMovedDataPath(
      operatingSystem: Platform.operatingSystem,
      environment: Platform.environment,
      supportDir: _preparedSupportDir,
    ),
  );
}

abstract class JobTimesStore {
  Future<Map<String, DateTime>> load();
  Future<void> save(Map<String, DateTime> times);
}

class MemoryJobTimesStore implements JobTimesStore {
  Map<String, DateTime> times = {};

  @override
  Future<Map<String, DateTime>> load() async => Map.of(times);

  @override
  Future<void> save(Map<String, DateTime> next) async {
    times = Map.of(next);
  }
}

class FileJobTimesStore implements JobTimesStore {
  FileJobTimesStore({Directory? directory})
      : _directory = directory; // ignore: prefer_initializing_formals

  final Directory? _directory;

  Future<File> _file() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return iveMovedDataFile(directory, 'job-times.json');
  }

  @override
  Future<Map<String, DateTime>> load() async {
    final file = await _file();
    if (!file.existsSync()) return {};
    try {
      return jobTimesFromJson(jsonDecode(await file.readAsString()));
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> save(Map<String, DateTime> times) async {
    final file = await _file();
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(jobTimesToJson(times))}\n',
    );
  }
}

class FileRunStore implements RunStore {
  FileRunStore({Directory? directory})
      : _directory = directory; // ignore: prefer_initializing_formals

  final Directory? _directory;

  Future<Directory> _folder() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return directory;
  }

  @override
  Future<List<MigrationRun>> load() async {
    final file = iveMovedDataFile(await _folder(), 'moves.json');
    if (!file.existsSync()) return [];
    try {
      return decodeMoves(await file.readAsString());
    } on FormatException {
      final copy = File('${file.path}.unreadable');
      if (!copy.existsSync()) await file.copy(copy.path);
      throw const StoreException('unreadable');
    }
  }

  @override
  Future<void> save(List<MigrationRun> runs) async {
    final file = iveMovedDataFile(await _folder(), 'moves.json');
    await file.writeAsString(encodeMoves(runs));
  }

  File _outboxFile(Directory folder) =>
      iveMovedDataFile(folder, 'playbook-outbox.json');

  Future<List<Map<String, Object>>> _readOutbox(File file) async {
    final cards = <Map<String, Object>>[];
    if (!file.existsSync()) return cards;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) cards.add(item.cast<String, Object>());
        }
      }
    } on FormatException {
      // Damaged outbox is replaced by the next write.
    }
    return cards;
  }

  @override
  Future<void> savePlaybookCard(Map<String, Object> card) async {
    final file = _outboxFile(await _folder());
    final cards = await _readOutbox(file);
    cards.removeWhere(
      (existing) =>
          existing['host'] == card['host'] && existing['path'] == card['path'],
    );
    cards.add(card);
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(cards)}\n',
    );
  }

  @override
  Future<List<Map<String, Object>>> loadPlaybookOutbox() async {
    return _readOutbox(_outboxFile(await _folder()));
  }

  @override
  Future<void> replacePlaybookOutbox(List<Map<String, Object>> cards) async {
    final file = _outboxFile(await _folder());
    if (cards.isEmpty) {
      if (file.existsSync()) await file.delete();
      return;
    }
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(cards)}\n',
    );
  }
}

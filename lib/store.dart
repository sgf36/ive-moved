import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/models.dart';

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

/// App data folder. Override with [IM_STORE_DIR] for Store screenshots /
/// isolated QA so the real `%APPDATA%\IveMoved` profile is never opened.
Directory resolveIveMovedDataDir([Directory? override]) {
  if (override != null) return override;
  final raw = Platform.environment['IM_STORE_DIR']?.trim();
  if (raw != null && raw.isNotEmpty) {
    return Directory(raw);
  }
  return Directory('${Platform.environment['APPDATA']}\\IveMoved');
}

class FileRunStore implements RunStore {
  FileRunStore({this._directory});

  final Directory? _directory;

  Future<Directory> _folder() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return directory;
  }

  @override
  Future<List<MigrationRun>> load() async {
    final file = File('${(await _folder()).path}\\moves.json');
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
    final file = File('${(await _folder()).path}\\moves.json');
    await file.writeAsString(encodeMoves(runs));
  }

  File _outboxFile(Directory folder) =>
      File('${folder.path}\\playbook-outbox.json');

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

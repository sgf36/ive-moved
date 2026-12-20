import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/store.dart';
import 'package:ive_moved/vault/connector.dart';

/// Persists which password manager the person connected (no secrets).
abstract class VaultPrefsStore {
  Future<VaultConnectorId?> loadSelected();
  Future<void> saveSelected(VaultConnectorId? id);
}

class MemoryVaultPrefs implements VaultPrefsStore {
  MemoryVaultPrefs([this.selected]);

  VaultConnectorId? selected;

  @override
  Future<VaultConnectorId?> loadSelected() async => selected;

  @override
  Future<void> saveSelected(VaultConnectorId? id) async {
    selected = id;
  }
}

class FileVaultPrefs implements VaultPrefsStore {
  FileVaultPrefs({this.directory});

  final Directory? directory;

  Future<File> _file() async {
    final folder = resolveIveMovedDataDir(directory);
    await folder.create(recursive: true);
    return iveMovedDataFile(folder, 'vault-settings.json');
  }

  @override
  Future<VaultConnectorId?> loadSelected() async {
    try {
      final file = await _file();
      if (!file.existsSync()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final raw = '${decoded['keeperId'] ?? ''}'.trim();
      if (raw.isEmpty) return null;
      for (final id in VaultConnectorId.values) {
        if (id.name == raw) return id;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<void> saveSelected(VaultConnectorId? id) async {
    final file = await _file();
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert({
        'keeperId': id?.name,
      })}\n',
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/store.dart';

/// API key settings live outside moves.json and the playbook.
class AiSettings {
  const AiSettings({
    this.providerId = 'openai',
    this.apiKey = '',
    this.baseUrl = '',
    this.model = '',
  });

  final String providerId;
  final String apiKey;
  final String baseUrl;
  final String model;

  bool get hasKey => apiKey.trim().isNotEmpty;

  bool get hasModel => model.trim().isNotEmpty;

  /// Key and a user-chosen model. The app never substitutes a default model.
  bool get isReady => hasKey && hasModel;

  AiSettings copyWith({
    String? providerId,
    String? apiKey,
    String? baseUrl,
    String? model,
    bool clearKey = false,
  }) {
    return AiSettings(
      providerId: providerId ?? this.providerId,
      apiKey: clearKey ? '' : apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
    );
  }

  Map<String, Object?> toJson() => {
    'providerId': providerId,
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
  };

  factory AiSettings.fromJson(Map<String, Object?> json) {
    return AiSettings(
      providerId: json['providerId'] as String? ?? 'openai',
      apiKey: json['apiKey'] as String? ?? '',
      baseUrl: json['baseUrl'] as String? ?? '',
      model: json['model'] as String? ?? '',
    );
  }
}

abstract class AiKeyStore {
  Future<AiSettings> load();
  Future<void> save(AiSettings settings);
}

class MemoryAiKeyStore implements AiKeyStore {
  MemoryAiKeyStore([this.settings = const AiSettings()]);

  AiSettings settings;

  @override
  Future<AiSettings> load() async => settings;

  @override
  Future<void> save(AiSettings next) async {
    settings = next;
  }
}

class FileAiKeyStore implements AiKeyStore {
  FileAiKeyStore({Directory? directory})
    : _directory = directory; // ignore: prefer_initializing_formals

  final Directory? _directory;

  Future<Directory> _folder() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return directory;
  }

  File _file(Directory folder) => iveMovedDataFile(folder, 'ai-settings.json');

  @override
  Future<AiSettings> load() async {
    final file = _file(await _folder());
    if (!file.existsSync()) return const AiSettings();
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const AiSettings();
      return AiSettings.fromJson(decoded.cast<String, Object?>());
    } on FormatException {
      return const AiSettings();
    }
  }

  @override
  Future<void> save(AiSettings settings) async {
    final file = _file(await _folder());
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(settings.toJson())}\n',
    );
  }
}

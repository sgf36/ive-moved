import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/review/review_policy.dart';
import 'package:ive_moved/store.dart';

abstract class ReviewPromptStore {
  Future<ReviewPromptRecord> load();
  Future<void> save(ReviewPromptRecord record);
}

class MemoryReviewPromptStore implements ReviewPromptStore {
  ReviewPromptRecord record = const ReviewPromptRecord();

  @override
  Future<ReviewPromptRecord> load() async => record;

  @override
  Future<void> save(ReviewPromptRecord next) async {
    record = next;
  }
}

class FileReviewPromptStore implements ReviewPromptStore {
  FileReviewPromptStore({Directory? directory})
      : _directory = directory; // ignore: prefer_initializing_formals

  final Directory? _directory;

  Future<File> _file() async {
    final folder = resolveIveMovedDataDir(_directory);
    await folder.create(recursive: true);
    return iveMovedDataFile(folder, 'review-prompt.json');
  }

  @override
  Future<ReviewPromptRecord> load() async {
    final file = await _file();
    if (!file.existsSync()) return const ReviewPromptRecord();
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const ReviewPromptRecord();
      return ReviewPromptRecord.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException {
      return const ReviewPromptRecord();
    }
  }

  @override
  Future<void> save(ReviewPromptRecord record) async {
    final file = await _file();
    await file.writeAsString(jsonEncode(record.toJson()));
  }
}

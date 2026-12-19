import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';

/// Opens a native CSV picker. Prefers `file_selector`; falls back to a
/// platform dialog script if the plugin is unavailable.
Future<String?> pickCsvPath() async {
  try {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv'],
          mimeTypes: ['text/csv', 'text/plain'],
          uniformTypeIdentifiers: [
            'public.comma-separated-values-text',
            'public.plain-text',
          ],
        ),
      ],
    );
    return file?.path;
  } catch (_) {
    return _pickCsvPathFallback();
  }
}

Future<String?> _pickCsvPathFallback() async {
  if (Platform.isWindows) {
    final script = r'''
Add-Type -AssemblyName System.Windows.Forms
$d = New-Object System.Windows.Forms.OpenFileDialog
$d.Filter = 'CSV (*.csv)|*.csv|All files (*.*)|*.*'
$d.Title = 'Import saved logins'
$d.Multiselect = $false
if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Write-Output $d.FileName
}
''';
    final result = await Process.run(
      'powershell',
      ['-NoProfile', '-STA', '-Command', script],
      stdoutEncoding: utf8,
    );
    if (result.exitCode != 0) return null;
    final path = (result.stdout as String).trim();
    return path.isEmpty ? null : path;
  }
  if (Platform.isMacOS) {
    final result = await Process.run('osascript', [
      '-e',
      'POSIX path of (choose file with prompt "Import saved logins" of type {"public.comma-separated-values-text", "public.plain-text"})',
    ]);
    if (result.exitCode != 0) return null;
    final path = (result.stdout as String).trim();
    return path.isEmpty ? null : path;
  }
  return null;
}

Future<String?> readCsvFile(String path) async {
  final file = File(path);
  if (!file.existsSync()) return null;
  return file.readAsString();
}

/// Native save dialog for a vault-update CSV. Returns the path written, or null.
Future<String?> saveCsvFile({
  required String suggestedName,
  required String contents,
  String dialogTitle = 'Save CSV',
}) async {
  try {
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv'],
          mimeTypes: ['text/csv', 'text/plain'],
          uniformTypeIdentifiers: [
            'public.comma-separated-values-text',
            'public.plain-text',
          ],
        ),
      ],
    );
    if (location == null) return null;
    final file = File(location.path);
    await file.writeAsString(contents, flush: true);
    return file.path;
  } catch (_) {
    return _saveCsvFileFallback(suggestedName: suggestedName, contents: contents);
  }
}

Future<String?> _saveCsvFileFallback({
  required String suggestedName,
  required String contents,
}) async {
  if (Platform.isWindows) {
    final safeName = suggestedName.replaceAll("'", "''");
    final script = '''
Add-Type -AssemblyName System.Windows.Forms
\$d = New-Object System.Windows.Forms.SaveFileDialog
\$d.Filter = 'CSV (*.csv)|*.csv|All files (*.*)|*.*'
\$d.Title = 'Export vault checklist (do not import)'
\$d.FileName = '$safeName'
if (\$d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
    Write-Output \$d.FileName
}
''';
    final result = await Process.run(
      'powershell',
      ['-NoProfile', '-STA', '-Command', script],
      stdoutEncoding: utf8,
    );
    if (result.exitCode != 0) return null;
    final path = (result.stdout as String).trim();
    if (path.isEmpty) return null;
    await File(path).writeAsString(contents, flush: true);
    return path;
  }
  if (Platform.isMacOS) {
    final result = await Process.run('osascript', [
      '-e',
      'POSIX path of (choose file name with prompt "Export vault checklist — do not import" default name "$suggestedName")',
    ]);
    if (result.exitCode != 0) return null;
    final path = (result.stdout as String).trim();
    if (path.isEmpty) return null;
    await File(path).writeAsString(contents, flush: true);
    return path;
  }
  return null;
}

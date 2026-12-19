import 'dart:convert';
import 'dart:io';

typedef VaultProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
  List<int>? stdinBytes,
});

/// Starts a process and does not wait for it (app / CLI unlock prompts).
typedef VaultDetachedLauncher = Future<bool> Function(
  String executable,
  List<String> arguments,
);

Future<bool> defaultVaultDetachedLaunch(
  String executable,
  List<String> arguments,
) async {
  try {
    await Process.start(
      executable,
      arguments,
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    return true;
  } catch (_) {
    return false;
  }
}

Future<ProcessResult> defaultVaultProcessRun(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
  List<int>? stdinBytes,
}) async {
  if (stdinBytes == null) {
    return Process.run(
      executable,
      arguments,
      environment: environment,
      runInShell: false,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
  }
  final process = await Process.start(
    executable,
    arguments,
    environment: environment,
    runInShell: false,
  );
  process.stdin.add(stdinBytes);
  await process.stdin.close();
  final stdout = await process.stdout.transform(utf8.decoder).join();
  final stderr = await process.stderr.transform(utf8.decoder).join();
  final code = await process.exitCode;
  return ProcessResult(process.pid, code, stdout, stderr);
}

Future<String?> findExecutable(
  String name, {
  List<String> windowsExtra = const [],
  List<String> macExtra = const [],
  VaultProcessRunner run = defaultVaultProcessRun,
}) async {
  final which = Platform.isWindows ? 'where' : 'which';
  final query = Platform.isWindows && !name.toLowerCase().endsWith('.exe')
      ? '$name.exe'
      : name;
  try {
    final result = await run(which, [query]);
    if (result.exitCode == 0) {
      final line = result.stdout
          .toString()
          .split(RegExp(r'\r?\n'))
          .map((s) => s.trim())
          .firstWhere((s) => s.isNotEmpty, orElse: () => '');
      if (line.isNotEmpty && await File(line).exists()) return line;
    }
  } catch (_) {}

  final extras = Platform.isWindows
      ? windowsExtra
      : Platform.isMacOS
          ? macExtra
          : const <String>[];
  for (final path in extras) {
    if (await File(path).exists()) return path;
  }

  if (Platform.isWindows) {
    final local = Platform.environment['LOCALAPPDATA'];
    if (local != null) {
      final winget = Directory('$local\\Microsoft\\WinGet\\Packages');
      if (await winget.exists()) {
        final needle = name.toLowerCase().endsWith('.exe')
            ? name.toLowerCase()
            : '${name.toLowerCase()}.exe';
        await for (final entity in winget.list(recursive: true)) {
          if (entity is File &&
              entity.path.toLowerCase().endsWith('\\$needle')) {
            return entity.path;
          }
        }
      }
    }
  }
  return null;
}

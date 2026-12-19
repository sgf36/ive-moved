import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ive_moved/mail/inventory.dart';

/// Errors from reading classic Outlook Desktop via COM.
class OutlookDesktopException implements Exception {
  const OutlookDesktopException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

/// Whether this build can attempt an Outlook Desktop inventory.
/// Classic Outlook COM is Windows-only. Honour [defaultTargetPlatform] so
/// iPad store screenshots (IM_SCREENSHOT_PLATFORM=ios on a Windows host) do
/// not show a desktop-only control.
bool outlookDesktopSupported() =>
    !kIsWeb &&
    Platform.isWindows &&
    defaultTargetPlatform == TargetPlatform.windows;

/// Reads recent Inbox senders from classic Outlook Desktop (Windows COM).
///
/// Prefers the profile account whose SMTP matches [accountEmail] when set.
/// Requires classic Outlook (Microsoft 365 Apps / perpetual), not the
/// Store-only "new Outlook" shell. Mail never leaves this computer.
class OutlookDesktopReader {
  OutlookDesktopReader({
    this.runProcess = Process.run,
    this.writeScript = _writeTempScript,
  });

  final Future<ProcessResult> Function(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment,
    bool runInShell,
    Encoding? stdoutEncoding,
    Encoding? stderrEncoding,
  }) runProcess;

  final Future<File> Function(String contents) writeScript;

  Future<List<MailCorrespondent>> listRecentCorrespondents({
    String? accountEmail,
    int maxMessages = 400,
  }) async {
    if (!outlookDesktopSupported()) {
      throw const OutlookDesktopException('not_windows');
    }
    final script = await writeScript(_powershellScript);
    try {
      final result = await runProcess(
        'powershell.exe',
        [
          '-NoProfile',
          '-NonInteractive',
          '-WindowStyle',
          'Hidden',
          '-ExecutionPolicy',
          'Bypass',
          '-File',
          script.path,
          '-MaxMessages',
          '$maxMessages',
          if (accountEmail != null && accountEmail.trim().isNotEmpty) ...[
            '-AccountEmail',
            accountEmail.trim(),
          ],
        ],
        runInShell: false,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      final stdout = result.stdout.toString().trim();
      final stderr = result.stderr.toString().trim();
      if (stdout.isEmpty) {
        throw OutlookDesktopException(
          'outlook_failed',
          stderr.isEmpty ? 'exit ${result.exitCode}' : stderr,
        );
      }
      return parseOutlookDesktopPayload(stdout);
    } finally {
      try {
        await script.delete();
      } catch (_) {}
    }
  }
}

/// Parses the JSON payload produced by the Outlook COM script.
List<MailCorrespondent> parseOutlookDesktopPayload(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    throw const OutlookDesktopException('outlook_failed', 'bad_json');
  }
  final map = Map<String, Object?>.from(decoded);
  if (map['ok'] != true) {
    final code = (map['code'] as String?)?.trim();
    final message = (map['message'] as String?)?.trim() ?? '';
    throw OutlookDesktopException(
      (code == null || code.isEmpty) ? 'outlook_failed' : code,
      message,
    );
  }
  final rows = map['correspondents'];
  if (rows is! List) return const [];
  final out = <MailCorrespondent>[];
  for (final row in rows) {
    if (row is! Map) continue;
    final email = ('${row['email'] ?? ''}').trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) continue;
    if (email.contains('noreply') || email.contains('no-reply')) continue;
    final countRaw = row['messageCount'];
    final count = countRaw is int
        ? countRaw
        : int.tryParse('$countRaw') ?? 0;
    if (count <= 0) continue;
    final lastRaw = '${row['lastSeen'] ?? ''}'.trim();
    out.add(
      MailCorrespondent(
        email: email,
        displayName: ('${row['displayName'] ?? email}').trim().isEmpty
            ? email
            : ('${row['displayName'] ?? email}').trim(),
        messageCount: count,
        lastSeen: lastRaw.isEmpty ? null : DateTime.tryParse(lastRaw)?.toLocal(),
      ),
    );
  }
  out.sort((a, b) => b.messageCount.compareTo(a.messageCount));
  return out;
}

Future<File> _writeTempScript(String contents) async {
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}'
    'ive_moved_outlook_${DateTime.now().microsecondsSinceEpoch}.ps1',
  );
  await file.writeAsString(contents, flush: true);
  return file;
}

/// Classic Outlook COM inventory. Kept as a single script so Dart only shells out.
const _powershellScript = r'''
param(
  [string]$AccountEmail = '',
  [int]$MaxMessages = 400
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Result($obj) {
  $obj | ConvertTo-Json -Compress -Depth 6
}

function Write-Fail([string]$Code, [string]$Message) {
  Write-Result @{ ok = $false; code = $Code; message = $Message }
}

function Get-OutlookApp {
  try {
    return [Runtime.InteropServices.Marshal]::GetActiveObject('Outlook.Application')
  } catch {
    return New-Object -ComObject Outlook.Application
  }
}

function Resolve-Sender($mail) {
  $addr = $null
  $name = ''
  try { $name = [string]$mail.SenderName } catch { $name = '' }
  try {
    if ([string]$mail.SenderEmailType -eq 'EX') {
      $sender = $mail.Sender
      if ($null -ne $sender) {
        try {
          $ex = $sender.GetExchangeUser()
          if ($null -ne $ex -and $ex.PrimarySmtpAddress) {
            $addr = [string]$ex.PrimarySmtpAddress
          }
        } catch {}
        if (-not $addr) {
          try {
            $dl = $sender.GetExchangeDistributionList()
            if ($null -ne $dl -and $dl.PrimarySmtpAddress) {
              $addr = [string]$dl.PrimarySmtpAddress
            }
          } catch {}
        }
      }
    }
  } catch {}
  if (-not $addr) {
    try { $addr = [string]$mail.SenderEmailAddress } catch { $addr = $null }
  }
  if (-not $addr) { return $null }
  return @{ email = $addr.Trim().ToLowerInvariant(); name = $name }
}

function Get-StoreInbox($store) {
  try {
    $folder = $store.GetDefaultFolder(6)
    if ($null -ne $folder) { return $folder }
  } catch {}
  try {
    $root = $store.GetRootFolder()
    foreach ($f in $root.Folders) {
      try {
        if ($f.Name -eq 'Inbox') { return $f }
      } catch {}
    }
  } catch {}
  return $null
}

try {
  $outlook = Get-OutlookApp
} catch {
  Write-Fail 'outlook_missing' $_.Exception.Message
  exit 0
}

try {
  $ns = $outlook.GetNamespace('MAPI')
  try { $null = $ns.Session } catch {}
  try { $ns.Logon() } catch {}

  $inboxes = New-Object System.Collections.ArrayList
  $matched = $false
  $want = $AccountEmail.Trim().ToLowerInvariant()

  if ($want) {
    foreach ($acc in $ns.Accounts) {
      try {
        $smtp = [string]$acc.SmtpAddress
        if (-not $smtp) { continue }
        if ($smtp.Trim().ToLowerInvariant() -ne $want) { continue }
        $store = $acc.DeliveryStore
        if ($null -eq $store) { continue }
        $inbox = Get-StoreInbox $store
        if ($null -ne $inbox) {
          [void]$inboxes.Add($inbox)
          $matched = $true
        }
      } catch {}
    }
  }

  if (-not $matched) {
    try {
      [void]$inboxes.Add($ns.GetDefaultFolder(6))
    } catch {
      Write-Fail 'outlook_no_inbox' $_.Exception.Message
      exit 0
    }
  }

  if ($inboxes.Count -eq 0) {
    Write-Fail 'outlook_no_inbox' 'No Inbox folder found in Outlook.'
    exit 0
  }

  $counts = @{}
  $names = @{}
  $lastSeen = @{}

  foreach ($inbox in $inboxes) {
    try {
      $items = $inbox.Items
      $items.Sort('[ReceivedTime]', $true)
      $total = [int]$items.Count
      $n = [Math]::Min($total, [Math]::Max(1, $MaxMessages))
      for ($i = 1; $i -le $n; $i++) {
        try {
          $mail = $items.Item($i)
          if ([int]$mail.Class -ne 43) { continue }
          $sender = Resolve-Sender $mail
          if ($null -eq $sender) { continue }
          $addr = [string]$sender.email
          if (-not $addr) { continue }
          if ($addr.Contains('noreply') -or $addr.Contains('no-reply')) { continue }
          if (-not $counts.ContainsKey($addr)) {
            $counts[$addr] = 0
            $names[$addr] = [string]$sender.name
            $lastSeen[$addr] = $null
          }
          $counts[$addr] = [int]$counts[$addr] + 1
          if (-not $names[$addr] -and $sender.name) {
            $names[$addr] = [string]$sender.name
          }
          try {
            $when = [DateTime]$mail.ReceivedTime
            if ($null -eq $lastSeen[$addr] -or $when -gt [DateTime]$lastSeen[$addr]) {
              $lastSeen[$addr] = $when
            }
          } catch {}
        } catch {}
      }
    } catch {}
  }

  $rows = New-Object System.Collections.ArrayList
  foreach ($entry in ($counts.GetEnumerator() | Sort-Object -Property Value -Descending)) {
    $iso = $null
    if ($null -ne $lastSeen[$entry.Key]) {
      try {
        $iso = ([DateTime]$lastSeen[$entry.Key]).ToUniversalTime().ToString('o')
      } catch { $iso = $null }
    }
    [void]$rows.Add(@{
      email = $entry.Key
      displayName = $(if ($names[$entry.Key]) { $names[$entry.Key] } else { $entry.Key })
      messageCount = [int]$entry.Value
      lastSeen = $iso
    })
  }

  Write-Result @{
    ok = $true
    matchedAccount = $matched
    correspondents = $rows
  }
} catch {
  Write-Fail 'outlook_failed' $_.Exception.Message
  exit 0
}
''';

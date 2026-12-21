import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/work_progress.dart';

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

/// One SMTP identity from classic Outlook (`ns.Accounts`).
class OutlookDesktopAccount {
  const OutlookDesktopAccount({required this.email, this.displayName = ''});

  final String email;
  final String displayName;
}

/// Reads recent senders from every mail folder and sends one approved notice
/// from classic Outlook Desktop (Windows COM).
///
/// Prefers the profile account whose SMTP matches [accountEmail] when set.
/// Requires classic Outlook (Microsoft 365 Apps / perpetual), not the
/// Store-only "new Outlook" shell. Mail never leaves this computer.
class OutlookDesktopReader {
  OutlookDesktopReader({
    this.runProcess = Process.run,
    this.startProcess = Process.start,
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
  })
  runProcess;

  final Future<Process> Function(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment,
    bool runInShell,
    ProcessStartMode mode,
  })
  startProcess;

  final Future<File> Function(String contents) writeScript;

  /// SMTP addresses signed into classic Outlook on this PC.
  Future<List<OutlookDesktopAccount>> listAccounts() async {
    if (!outlookDesktopSupported()) {
      throw const OutlookDesktopException('not_windows');
    }
    final script = await writeScript(_powershellListAccountsScript);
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
      return parseOutlookDesktopAccountsPayload(stdout);
    } finally {
      try {
        await script.delete();
      } catch (_) {}
    }
  }

  Future<List<MailCorrespondent>> listRecentCorrespondents({
    String? accountEmail,
    String? leavingEmail,
    String? arrivingEmail,
    int maxMessages = 800,
    WorkProgressCallback? onProgress,
  }) async {
    if (!outlookDesktopSupported()) {
      throw const OutlookDesktopException('not_windows');
    }
    final script = await writeScript(_powershellScript);
    final progressFile = File('${script.path}.progress');
    final mailbox = accountEmail?.trim() ?? '';
    onProgress?.call(
      WorkTick(
        phase: WorkPhase.readingOutlook,
        mailbox: mailbox.isEmpty ? null : mailbox,
      ),
    );
    try {
      final args = [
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
        '-ProgressPath',
        progressFile.path,
        if (accountEmail != null && accountEmail.trim().isNotEmpty) ...[
          '-AccountEmail',
          accountEmail.trim(),
        ],
        if (leavingEmail != null && leavingEmail.trim().isNotEmpty) ...[
          '-LeavingEmail',
          leavingEmail.trim(),
        ],
        if (arrivingEmail != null && arrivingEmail.trim().isNotEmpty) ...[
          '-ArrivingEmail',
          arrivingEmail.trim(),
        ],
      ];
      late final String stdout;
      late final String stderr;
      late final int exitCode;
      if (onProgress != null) {
        final process = await startProcess(
          'powershell.exe',
          args,
          runInShell: false,
        );
        final timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
          _emitOutlookProgress(progressFile, mailbox, onProgress);
        });
        try {
          stdout = (await process.stdout.transform(utf8.decoder).join()).trim();
          stderr = (await process.stderr.transform(utf8.decoder).join()).trim();
          exitCode = await process.exitCode;
        } finally {
          timer.cancel();
          _emitOutlookProgress(progressFile, mailbox, onProgress);
        }
      } else {
        final result = await runProcess(
          'powershell.exe',
          args,
          runInShell: false,
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );
        stdout = result.stdout.toString().trim();
        stderr = result.stderr.toString().trim();
        exitCode = result.exitCode;
      }
      if (stdout.isEmpty) {
        throw OutlookDesktopException(
          'outlook_failed',
          stderr.isEmpty ? 'exit $exitCode' : stderr,
        );
      }
      return parseOutlookDesktopPayload(stdout);
    } finally {
      try {
        await script.delete();
      } catch (_) {}
      try {
        if (await progressFile.exists()) await progressFile.delete();
      } catch (_) {}
    }
  }

  void _emitOutlookProgress(
    File progressFile,
    String mailbox,
    WorkProgressCallback onProgress,
  ) {
    try {
      if (!progressFile.existsSync()) return;
      final parts = progressFile.readAsStringSync().trim().split('\t');
      if (parts.length < 2) return;
      final done = int.tryParse(parts[0]) ?? 0;
      final total = int.tryParse(parts[1]) ?? 0;
      onProgress(
        WorkTick(
          phase: WorkPhase.readingOutlook,
          mailbox: mailbox.isEmpty ? null : mailbox,
          done: done,
          total: total,
        ),
      );
    } catch (_) {}
  }

  /// Sends one approved notice from classic Outlook on this PC.
  ///
  /// Used when work/school OAuth is blocked. The message is sent by the
  /// already-signed-in Outlook profile, not by Graph/Gmail.
  Future<void> sendMail({
    required String to,
    required String subject,
    required String bodyText,
    String? accountEmail,
    String replyTo = '',
  }) async {
    if (!outlookDesktopSupported()) {
      throw const OutlookDesktopException('not_windows');
    }
    final trimmedTo = to.trim();
    if (trimmedTo.isEmpty || !trimmedTo.contains('@')) {
      throw const OutlookDesktopException('outlook_failed', 'bad_to');
    }
    final from = accountEmail?.trim() ?? '';
    if (from.isEmpty || !from.contains('@')) {
      throw const OutlookDesktopException('outlook_no_account', 'pick_account');
    }
    final script = await writeScript(_powershellSendScript);
    final payload = File('${script.path}.json');
    await payload.writeAsString(
      jsonEncode({
        'to': trimmedTo,
        'subject': subject,
        'body': bodyText,
        'accountEmail': from,
        if (safeReplyToAddress(replyTo) != null)
          'replyTo': safeReplyToAddress(replyTo),
      }),
      flush: true,
    );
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
          '-PayloadPath',
          payload.path,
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
      parseOutlookDesktopSendPayload(stdout);
    } finally {
      try {
        await script.delete();
      } catch (_) {}
      try {
        await payload.delete();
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
    final count = countRaw is int ? countRaw : int.tryParse('$countRaw') ?? 0;
    if (count <= 0) continue;
    final lastRaw = '${row['lastSeen'] ?? ''}'.trim();
    out.add(
      MailCorrespondent(
        email: email,
        displayName: ('${row['displayName'] ?? email}').trim().isEmpty
            ? email
            : ('${row['displayName'] ?? email}').trim(),
        messageCount: count,
        lastSeen: lastRaw.isEmpty
            ? null
            : DateTime.tryParse(lastRaw)?.toLocal(),
      ),
    );
  }
  out.sort((a, b) => b.messageCount.compareTo(a.messageCount));
  return out;
}

/// Parses the JSON payload from the Outlook COM account-list script.
List<OutlookDesktopAccount> parseOutlookDesktopAccountsPayload(String raw) {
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
  final rows = map['accounts'];
  final list = <Object?>[if (rows is List) ...rows else if (rows is Map) rows];
  final out = <OutlookDesktopAccount>[];
  final seen = <String>{};
  for (final row in list) {
    if (row is! Map) continue;
    final email = ('${row['email'] ?? ''}').trim().toLowerCase();
    if (email.isEmpty || !email.contains('@') || !seen.add(email)) continue;
    final name = ('${row['displayName'] ?? ''}').trim();
    out.add(
      OutlookDesktopAccount(
        email: email,
        displayName: name.isEmpty ? email : name,
      ),
    );
  }
  return out;
}

/// Parses the JSON payload from the Outlook COM send script.
void parseOutlookDesktopSendPayload(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    throw const OutlookDesktopException('outlook_failed', 'bad_json');
  }
  final map = Map<String, Object?>.from(decoded);
  if (map['ok'] == true) return;
  final code = (map['code'] as String?)?.trim();
  final message = (map['message'] as String?)?.trim() ?? '';
  throw OutlookDesktopException(
    (code == null || code.isEmpty) ? 'outlook_failed' : code,
    message,
  );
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
  [string]$LeavingEmail = '',
  [string]$ArrivingEmail = '',
  [int]$MaxMessages = 800,
  [string]$ProgressPath = ''
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Result($obj) {
  $obj | ConvertTo-Json -Compress -Depth 6
}

function Write-ScanProgress([int]$done, [int]$total) {
  if (-not $ProgressPath) { return }
  try {
    Set-Content -Path $ProgressPath -Value ("{0}`t{1}" -f $done, $total) -Encoding UTF8
  } catch {}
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

function Test-OriginallyToLeaving($mail, [string]$Leaving) {
  $parts = New-Object System.Collections.ArrayList
  try { [void]$parts.Add([string]$mail.To) } catch {}
  try { [void]$parts.Add([string]$mail.CC) } catch {}
  try {
    $raw = [string]$mail.PropertyAccessor.GetProperty('http://schemas.microsoft.com/mapi/proptag/0x007D001E')
    if ($raw) { [void]$parts.Add($raw) }
  } catch {}
  $blob = ($parts -join "`n")
  if (-not $blob) { return $false }
  $pattern = '(?i)(^|[<\s,;:"''])' + [regex]::Escape($Leaving) + '([>\s,;"'']|$)'
  return [regex]::IsMatch($blob, $pattern)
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

function Test-SkipFolder($folder, $store) {
  $skipIds = New-Object System.Collections.ArrayList
  foreach ($id in 3, 4, 16, 23) {
    try {
      $skip = $store.GetDefaultFolder($id)
      if ($null -ne $skip) { [void]$skipIds.Add([string]$skip.EntryID) }
    } catch {}
  }
  try {
    if ($skipIds -contains [string]$folder.EntryID) { return $true }
  } catch {}
  $name = ''
  try { $name = [string]$folder.Name } catch {}
  $lower = $name.ToLowerInvariant()
  $skipNames = @(
    'deleted items', 'deleted messages', 'junk email', 'junk', 'spam',
    'drafts', 'outbox', 'sync issues', 'conflicts', 'local failures',
    'server failures'
  )
  return $skipNames -contains $lower
}

function Add-MailFolders($folder, $store, $list) {
  if ($null -eq $folder) { return }
  if (-not (Test-SkipFolder $folder $store)) {
    $mailFolder = $true
    try { $mailFolder = ([int]$folder.DefaultItemType -eq 0) } catch {}
    if ($mailFolder) { [void]$list.Add($folder) }
  }
  try {
    foreach ($child in $folder.Folders) {
      Add-MailFolders $child $store $list
    }
  } catch {}
}

function Get-StoreMailFolders($store) {
  $list = New-Object System.Collections.ArrayList
  try {
    Add-MailFolders $store.GetRootFolder() $store $list
  } catch {}
  if ($list.Count -eq 0) {
    try {
      $inbox = $store.GetDefaultFolder(6)
      if ($null -ne $inbox) { [void]$list.Add($inbox) }
    } catch {}
  }
  return $list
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

  $folders = New-Object System.Collections.ArrayList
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
        foreach ($folder in (Get-StoreMailFolders $store)) {
          [void]$folders.Add($folder)
        }
        if ($folders.Count -gt 0) { $matched = $true }
      } catch {}
    }
  }

  if (-not $matched) {
    if ($want) {
      Write-Fail 'outlook_no_account' "No Outlook account matching $want"
      exit 0
    }
    try {
      $store = $ns.DefaultStore
      foreach ($folder in (Get-StoreMailFolders $store)) {
        [void]$folders.Add($folder)
      }
    } catch {
      Write-Fail 'outlook_no_inbox' $_.Exception.Message
      exit 0
    }
  }

  if ($folders.Count -eq 0) {
    Write-Fail 'outlook_no_inbox' 'No mail folders found in Outlook.'
    exit 0
  }

  $counts = @{}
  $names = @{}
  $lastSeen = @{}
  $leaving = $LeavingEmail.Trim().ToLowerInvariant()
  $arriving = $ArrivingEmail.Trim().ToLowerInvariant()
  $scanForward = $false
  if ($leaving -and $arriving) {
    $scanForward = $true
  }

  $scanTotal = 0
  foreach ($folder in $folders) {
    try {
      $scanTotal += [Math]::Min([int]$folder.Items.Count, [Math]::Max(1, $MaxMessages))
    } catch {}
  }
  $scanDone = 0
  Write-ScanProgress $scanDone $scanTotal

  foreach ($folder in $folders) {
    try {
      $items = $folder.Items
      $items.Sort('[ReceivedTime]', $true)
      $total = [int]$items.Count
      $n = [Math]::Min($total, [Math]::Max(1, $MaxMessages))
      for ($i = 1; $i -le $n; $i++) {
        $scanDone += 1
        if (($scanDone % 5) -eq 0) { Write-ScanProgress $scanDone $scanTotal }
        try {
          $mail = $items.Item($i)
          if ([int]$mail.Class -ne 43) { continue }
          $sender = Resolve-Sender $mail
          if ($null -eq $sender) { continue }
          $addr = [string]$sender.email
          if (-not $addr) { continue }
          if ($addr.Contains('noreply') -or $addr.Contains('no-reply')) { continue }
          if ($scanForward) {
            if ($addr -eq $leaving -or $addr -eq $arriving) { continue }
            if (-not (Test-OriginallyToLeaving $mail $leaving)) { continue }
          }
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
  Write-ScanProgress $scanDone $scanTotal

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

const _powershellSendScript = r'''
param(
  [Parameter(Mandatory = $true)]
  [string]$PayloadPath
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

try {
  $raw = Get-Content -LiteralPath $PayloadPath -Raw -Encoding UTF8
  $payload = $raw | ConvertFrom-Json
} catch {
  Write-Fail 'outlook_failed' $_.Exception.Message
  exit 0
}

$to = [string]$payload.to
$subject = [string]$payload.subject
$body = [string]$payload.body
$want = ([string]$payload.accountEmail).Trim().ToLowerInvariant()
$replyTo = ([string]$payload.replyTo).Trim()
if (-not $to -or -not $to.Contains('@')) {
  Write-Fail 'outlook_failed' 'bad_to'
  exit 0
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
  if (-not $want) {
    Write-Fail 'outlook_no_account' 'pick_account'
    exit 0
  }
  $matched = $null
  $matchedIndex = 0
  for ($i = 1; $i -le $ns.Accounts.Count; $i++) {
    try {
      $acc = $ns.Accounts.Item($i)
      $smtp = [string]$acc.SmtpAddress
      if ($smtp -and $smtp.Trim().ToLowerInvariant() -eq $want) {
        $matched = $acc
        $matchedIndex = $i
        break
      }
    } catch {}
  }
  if ($null -eq $matched -or $matchedIndex -lt 1) {
    Write-Fail 'outlook_no_account' "No Outlook account matching $want"
    exit 0
  }
  # CreateItem() lands in the default Outlook store, so SendUsingAccount
  # alone can still send from the default Exchange mailbox. Create the
  # item in the chosen account's Drafts folder, then set SendUsingAccount.
  $store = $matched.DeliveryStore
  if ($null -eq $store) {
    Write-Fail 'outlook_no_account' "No delivery store for $want"
    exit 0
  }
  $drafts = $store.GetDefaultFolder(16)
  $item = $drafts.Items.Add(0)
  try { $item.SendUsingAccount = $ns.Accounts.Item($matchedIndex) } catch {}
  $item.To = $to
  $item.Subject = $subject
  $item.Body = $body
  if ($replyTo -and $replyTo.Contains('@') -and -not $replyTo.Contains("`n") -and -not $replyTo.Contains("`r")) {
    # Leave Reply-To as the SMTP address. Resolving it binds the default mailbox.
    try {
      $item.PropertyAccessor.SetProperty(
        'http://schemas.microsoft.com/mapi/string/{00020386-0000-0000-C000-000000000046}/Reply-To',
        $replyTo
      )
    } catch {}
    try {
      $recip = $item.ReplyRecipients.Add($replyTo)
      $recip.Address = $replyTo
    } catch {}
  }
  $item.Save()
  try { $item.SendUsingAccount = $ns.Accounts.Item($matchedIndex) } catch {}
  $itemStore = ''
  $wantStore = ''
  try { $itemStore = [string]$item.Parent.StoreID } catch {}
  try { $wantStore = [string]$store.StoreID } catch {}
  if (-not $wantStore -or -not $itemStore -or $itemStore -ne $wantStore) {
    try { $item.Delete() } catch {}
    Write-Fail 'outlook_no_account' "Draft store does not match $want"
    exit 0
  }
  # PowerShell often reads SendUsingAccount back empty even when the draft
  # is already in the chosen account store. An empty value is not a mismatch.
  $using = ''
  try {
    $usingAcc = $item.SendUsingAccount
    if ($null -ne $usingAcc) { $using = [string]$usingAcc.SmtpAddress }
  } catch {}
  if ($using -and $using.Trim().ToLowerInvariant() -ne $want) {
    try { $item.Delete() } catch {}
    Write-Fail 'outlook_no_account' "SendUsingAccount is $using, not $want"
    exit 0
  }
  $senderSmtp = ''
  try {
    $senderType = [string]$item.SenderEmailType
    $senderAddr = [string]$item.SenderEmailAddress
    if ($senderType -eq 'SMTP') {
      $senderSmtp = $senderAddr
    } elseif ($senderType -eq 'EX') {
      try {
        $ex = $item.Sender.GetExchangeUser()
        if ($null -ne $ex -and $ex.PrimarySmtpAddress) {
          $senderSmtp = [string]$ex.PrimarySmtpAddress
        }
      } catch {}
    } elseif ($senderAddr -and $senderAddr.Contains('@')) {
      $senderSmtp = $senderAddr
    }
  } catch {}
  if ($senderSmtp -and $senderSmtp.Trim().ToLowerInvariant() -ne $want) {
    try { $item.Delete() } catch {}
    Write-Fail 'outlook_no_account' "Sender is $senderSmtp, not $want"
    exit 0
  }
  $item.Send()
  Write-Result @{ ok = $true }
} catch {
  Write-Fail 'outlook_failed' $_.Exception.Message
  exit 0
}
''';

const _powershellListAccountsScript = r'''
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
  $accounts = New-Object System.Collections.ArrayList
  foreach ($acc in $ns.Accounts) {
    try {
      $smtp = [string]$acc.SmtpAddress
      if (-not $smtp) { continue }
      $name = ''
      try { $name = [string]$acc.DisplayName } catch { $name = '' }
      [void]$accounts.Add(@{
        email = $smtp.Trim().ToLowerInvariant()
        displayName = $(if ($name) { $name } else { $smtp.Trim() })
      })
    } catch {}
  }
  Write-Result @{ ok = $true; accounts = $accounts }
} catch {
  Write-Fail 'outlook_failed' $_.Exception.Message
  exit 0
}
''';

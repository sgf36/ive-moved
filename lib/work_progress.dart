/// Live status for work the app runs in the background.
///
/// Mail clients report counts only. The UI turns [phase] into a sentence.
enum WorkPhase {
  working,
  readingMail,
  readingHeaders,
  readingOutlook,
  playbookLookup,
  researchingProviders,
  sending,
  vaultPull,
  vaultUpdate,
  vaultSetup,
  connectingMailbox,
  mailboxAction,
  verificationLook,
  importing,
  notify,
  suggesting,
}

class WorkTick {
  const WorkTick({
    required this.phase,
    this.mailbox,
    this.detail,
    this.done = 0,
    this.total = 0,
    this.mailboxIndex = 0,
    this.mailboxTotal = 0,
  });

  final WorkPhase phase;
  final String? mailbox;
  final String? detail;
  final int done;
  final int total;
  final int mailboxIndex;
  final int mailboxTotal;

  double? get value {
    if (total <= 0) return null;
    return (done / total).clamp(0.0, 1.0);
  }

  bool showsOn(Set<WorkPhase> phases, {String? detail, String? mailbox}) {
    if (!phases.contains(phase)) return false;
    if (detail != null && (this.detail ?? '') != detail) return false;
    if (mailbox != null &&
        (this.mailbox ?? '').trim().toLowerCase() !=
            mailbox.trim().toLowerCase()) {
      return false;
    }
    return true;
  }

  WorkTick copyWith({
    WorkPhase? phase,
    String? mailbox,
    String? detail,
    int? done,
    int? total,
    int? mailboxIndex,
    int? mailboxTotal,
  }) {
    return WorkTick(
      phase: phase ?? this.phase,
      mailbox: mailbox ?? this.mailbox,
      detail: detail ?? this.detail,
      done: done ?? this.done,
      total: total ?? this.total,
      mailboxIndex: mailboxIndex ?? this.mailboxIndex,
      mailboxTotal: mailboxTotal ?? this.mailboxTotal,
    );
  }
}

typedef WorkProgressCallback = void Function(WorkTick tick);

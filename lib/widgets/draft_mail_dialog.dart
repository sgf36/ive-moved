import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/theme.dart';

/// One provider request, shown like a message in a desktop mail app.
class DraftMailItem {
  const DraftMailItem({
    required this.id,
    required this.label,
    required this.to,
    required this.subject,
    required this.body,
    this.replyTo = '',
  });

  final String id;
  final String label;
  final String to;
  final String subject;
  final String body;
  final String replyTo;

  String get clipboardText {
    final reply = replyTo.trim();
    return [
      'To: $to',
      if (reply.isNotEmpty) 'Reply-To: $reply',
      'Subject: $subject',
      '',
      body,
    ].join('\n');
  }
}

/// What the user chose in the draft review window.
class DraftMailChoice {
  const DraftMailChoice.send(this.ids, {this.fromEmail});

  /// Draft ids to send. One id sends only that draft.
  final List<String> ids;

  /// Mailbox the user saw as the From address, if one was shown.
  final String? fromEmail;
}

/// Ask how provider-request drafts should be written.
Future<({String subject, String body})?> showDraftWordingDialog({
  required BuildContext context,
  required String subject,
  required String body,
}) {
  return showDialog<({String subject, String body})>(
    context: context,
    useRootNavigator: true,
    builder: (context) => DraftWordingDialog(subject: subject, body: body),
  );
}

/// Mail-app layout: draft list on the left, selected draft on the right.
///
/// Returns the drafts to send, or `null` when the user closes the window.
Future<DraftMailChoice?> showDraftMailDialog({
  required BuildContext context,
  required String title,
  required List<DraftMailItem> drafts,
  String? fromLine,
  String? fromEmail,
  String? note,
  Future<String?> Function()? onChangeFrom,
}) {
  return showDialog<DraftMailChoice>(
    context: context,
    useRootNavigator: true,
    builder: (context) => DraftMailDialog(
      title: title,
      drafts: drafts,
      fromLine: fromLine,
      fromEmail: fromEmail,
      note: note,
      onChangeFrom: onChangeFrom,
    ),
  );
}

class DraftWordingDialog extends StatefulWidget {
  const DraftWordingDialog({
    super.key,
    required this.subject,
    required this.body,
  });

  final String subject;
  final String body;

  @override
  State<DraftWordingDialog> createState() => _DraftWordingDialogState();
}

class _DraftWordingDialogState extends State<DraftWordingDialog> {
  late final TextEditingController _subject;
  late final TextEditingController _body;

  @override
  void initState() {
    super.initState();
    _subject = TextEditingController(text: widget.subject);
    _body = TextEditingController(text: widget.body);
  }

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  void _continue() {
    final subject = _subject.text.trim();
    final body = _body.text.trim();
    if (subject.isEmpty || body.isEmpty) return;
    Navigator.pop(context, (subject: subject, body: body));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final width = (size.width - 48).clamp(320.0, 640.0);
    return Dialog(
      key: const Key('draft-wording-dialog'),
      backgroundColor: Imoved.elevated,
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.draftWordingTitle,
                  style: Imoved.title.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(l10n.draftWordingBody, style: Imoved.quiet),
                const SizedBox(height: 16),
                Text(l10n.draftMailSubjectLabel, style: Imoved.label),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('draft-wording-subject'),
                  controller: _subject,
                  style: Imoved.body,
                  decoration: const InputDecoration(isDense: true),
                ),
                const SizedBox(height: 14),
                Text(l10n.draftWordingMessage, style: Imoved.label),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('draft-wording-body'),
                  controller: _body,
                  style: Imoved.body,
                  minLines: 8,
                  maxLines: 12,
                  decoration: const InputDecoration(isDense: true),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.draftNoticeCancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('draft-wording-continue'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _continue,
                      child: Text(l10n.draftWordingContinue),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DraftMailDialog extends StatefulWidget {
  const DraftMailDialog({
    super.key,
    required this.title,
    required this.drafts,
    this.fromLine,
    this.fromEmail,
    this.note,
    this.onChangeFrom,
  });

  final String title;
  final List<DraftMailItem> drafts;
  final String? fromLine;
  final String? fromEmail;
  final String? note;
  final Future<String?> Function()? onChangeFrom;

  @override
  State<DraftMailDialog> createState() => _DraftMailDialogState();
}

class _DraftMailDialogState extends State<DraftMailDialog> {
  final _listScroll = ScrollController();
  final _previewScroll = ScrollController();
  var _selected = 0;
  var _copied = false;
  late String? _fromEmail = widget.fromEmail;
  late String? _fromLine = widget.fromLine;

  @override
  void dispose() {
    _listScroll.dispose();
    _previewScroll.dispose();
    super.dispose();
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final width = (size.width - 48).clamp(320.0, 980.0);
    final height = (size.height - 48).clamp(360.0, 680.0);
    final stacked = width < 640;
    final drafts = widget.drafts;
    if (drafts.isEmpty) {
      return const SizedBox.shrink();
    }
    final selected = _selected < 0
        ? 0
        : (_selected >= drafts.length ? drafts.length - 1 : _selected);
    final current = drafts[selected];

    final list = _DraftList(
      controller: _listScroll,
      drafts: drafts,
      selected: selected,
      onSelect: (index) => setState(() {
        _selected = index;
        _copied = false;
      }),
    );
    final preview = _DraftPreview(controller: _previewScroll, draft: current);

    return Dialog(
      key: const Key('draft-mail-dialog'),
      backgroundColor: Imoved.elevated,
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Imoved.title.copyWith(fontSize: 22),
                    ),
                  ),
                  Text(l10n.draftMailCount(drafts.length), style: Imoved.label),
                ],
              ),
            ),
            if (_fromLine != null || widget.note != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_fromLine != null)
                      Row(
                        children: [
                          Expanded(
                            child: Text(_fromLine!, style: Imoved.label),
                          ),
                          if (widget.onChangeFrom != null)
                            TextButton(
                              key: const Key('draft-mail-change-from'),
                              onPressed: () async {
                                final next = await widget.onChangeFrom!();
                                if (!mounted || next == null || next.isEmpty) {
                                  return;
                                }
                                setState(() {
                                  _fromEmail = next;
                                  _fromLine = l10n.peopleSendFrom(next);
                                });
                              },
                              child: Text(l10n.draftMailChangeFrom),
                            ),
                        ],
                      ),
                    if (widget.note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.note!,
                        style: Imoved.quiet.copyWith(fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            const Divider(height: 1, color: Imoved.line),
            Expanded(
              child: stacked
                  ? Column(
                      children: [
                        SizedBox(height: 180, child: list),
                        const Divider(height: 1, color: Imoved.line),
                        Expanded(child: preview),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: 280, child: list),
                        const VerticalDivider(width: 1, color: Imoved.line),
                        Expanded(child: preview),
                      ],
                    ),
            ),
            const Divider(height: 1, color: Imoved.line),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.draftNoticeCancel),
                  ),
                  OutlinedButton(
                    key: const Key('draft-mail-copy-selected'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _copy(current.clipboardText),
                    child: Text(
                      _copied
                          ? l10n.draftNoticeCopied
                          : l10n.draftMailCopySelected,
                    ),
                  ),
                  if (drafts.length > 1)
                    OutlinedButton(
                      key: const Key('draft-mail-copy-all'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _copy(
                        drafts
                            .map((draft) => draft.clipboardText)
                            .join('\n\n—\n\n'),
                      ),
                      child: Text(l10n.draftMailCopyAll),
                    ),
                  FilledButton(
                    key: const Key('draft-mail-send-selected'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      DraftMailChoice.send([current.id], fromEmail: _fromEmail),
                    ),
                    child: Text(l10n.draftMailSendSelected),
                  ),
                  if (drafts.length > 1)
                    FilledButton(
                      key: const Key('draft-mail-send-all'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        DraftMailChoice.send([
                          for (final draft in drafts) draft.id,
                        ], fromEmail: _fromEmail),
                      ),
                      child: Text(l10n.draftMailSendAll),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftList extends StatelessWidget {
  const _DraftList({
    required this.controller,
    required this.drafts,
    required this.selected,
    required this.onSelect,
  });

  final ScrollController controller;
  final List<DraftMailItem> drafts;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: controller,
      thumbVisibility: true,
      child: ListView.builder(
        controller: controller,
        key: const Key('draft-mail-list'),
        itemCount: drafts.length,
        itemBuilder: (context, index) {
          final draft = drafts[index];
          final on = index == selected;
          return Material(
            color: on ? Imoved.hover : Colors.transparent,
            child: InkWell(
              key: Key('draft-mail-item-$index'),
              onTap: () => onSelect(index),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: on ? Imoved.recorded : Colors.transparent,
                      width: 3,
                    ),
                    bottom: const BorderSide(color: Imoved.line),
                  ),
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Imoved.body.copyWith(
                        fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      draft.to,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Imoved.label,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      draft.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Imoved.quiet.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DraftPreview extends StatelessWidget {
  const _DraftPreview({required this.controller, required this.draft});

  final ScrollController controller;
  final DraftMailItem draft;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scrollbar(
      controller: controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: controller,
        key: const Key('draft-mail-preview'),
        padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(draft.subject, style: Imoved.title.copyWith(fontSize: 20)),
            const SizedBox(height: 12),
            Text('${l10n.draftNoticeTo}: ${draft.to}', style: Imoved.label),
            if (draft.replyTo.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${l10n.draftMailReplyTo}: ${draft.replyTo}',
                style: Imoved.label,
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '${l10n.draftMailSubjectLabel}: ${draft.subject}',
              style: Imoved.label,
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: Imoved.line),
            const SizedBox(height: 16),
            Text(draft.body, style: Imoved.body),
          ],
        ),
      ),
    );
  }
}

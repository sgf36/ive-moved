import 'package:flutter/material.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/work_progress.dart';

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.autofocus = false,
    this.onSubmitted,
    this.action = TextInputAction.next,
    this.email = false,
    this.readOnly = false,
    this.obscure = false,
    this.fieldKey,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction action;
  final bool email;
  final bool readOnly;
  final bool obscure;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Imoved.label),
        const SizedBox(height: 8),
        TextField(
          key: fieldKey,
          controller: controller,
          autofocus: autofocus,
          keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
          textInputAction: action,
          autocorrect: false,
          enableSuggestions: !email && !obscure,
          readOnly: readOnly,
          obscureText: obscure,
          cursorColor: Imoved.ink,
          style: Imoved.body,
          onSubmitted: onSubmitted,
          scrollPadding: const EdgeInsets.all(80),
          decoration: InputDecoration(hintText: hint, errorText: error),
        ),
      ],
    );
  }
}

class MoveRail extends StatelessWidget {
  const MoveRail({
    super.key,
    required this.runs,
    required this.selectedId,
    required this.today,
    required this.showNewMove,
    required this.onNewMove,
    required this.onSelect,
    required this.onSettings,
    required this.onMailbox,
    required this.onRemove,
    this.width,
  });

  final List<MigrationRun> runs;
  final String? selectedId;
  final DateTime today;
  final bool showNewMove;
  final VoidCallback onNewMove;
  final ValueChanged<String> onSelect;
  final VoidCallback onSettings;
  final VoidCallback onMailbox;
  final ValueChanged<String> onRemove;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topPad = 22.0 +
        (Imoved.macShell
            ? Imoved.macTitlebarInset
            : 0.0);
    return SizedBox(
      width: width ?? Imoved.sidebarWidth,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xFF0B0B0E),
          border: Border(right: BorderSide(color: Imoved.line)),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(16, topPad, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsetsDirectional.only(start: 6, end: 4),
                child: BrandMark(size: 28),
              ),
              const SizedBox(height: 22),
              if (runs.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 10, bottom: 6),
                  child: Text(l10n.yourMoves, style: Imoved.label),
                ),
                Expanded(
                  child: _RailMovesList(
                    runs: runs,
                    selectedId: selectedId,
                    today: today,
                    onSelect: onSelect,
                    onRemove: onRemove,
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(height: 6),
              _RailNav(
                icon: Icons.mail_outline_rounded,
                label: l10n.mailbox,
                onPressed: onMailbox,
              ),
              _RailNav(
                icon: Icons.tune_rounded,
                label: l10n.settings,
                onPressed: onSettings,
              ),
              if (showNewMove) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onNewMove,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l10n.newMove),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RailNav extends StatefulWidget {
  const _RailNav({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_RailNav> createState() => _RailNavState();
}

class _RailNavState extends State<_RailNav> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: _hover ? Imoved.hover : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: widget.onPressed,
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Imoved.railRowMin),
            child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(widget.icon, size: 18, color: Imoved.muted),
                const SizedBox(width: 10),
                Text(
                  widget.label,
                  style: Imoved.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Imoved.muted,
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoveTile extends StatefulWidget {
  const _MoveTile({
    required this.run,
    required this.today,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  final MigrationRun run;
  final DateTime today;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  State<_MoveTile> createState() => _MoveTileState();
}

class _MoveTileState extends State<_MoveTile> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final open = widget.run.isOpenOn(widget.today);
    final subtitle = !open
        ? l10n.ended
        : widget.run.visibleAccounts.isEmpty
            ? l10n.noLoginsYet
            : l10n.recordedProgress(
                widget.run.recordedCount,
                widget.run.visibleAccounts.length,
              );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: widget.selected
            ? Imoved.elevated
            : _hover
                ? Imoved.hover
                : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.transparent,
          child: Stack(
            children: [
              if (widget.selected)
                PositionedDirectional(
                  start: 0,
                  top: 10,
                  bottom: 10,
                  child: Container(
                    width: 2.5,
                    decoration: BoxDecoration(
                      color: Imoved.recorded,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: Imoved.railRowMin),
                child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.run.oldEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Imoved.body.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: widget.selected ? Imoved.ink : Imoved.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(subtitle, style: Imoved.label),
                        ],
                      ),
                    ),
                    RemoveCircleButton(
                      buttonKey: Key('remove-move-${widget.run.id}'),
                      tooltip: l10n.removeThisMove,
                      onPressed: widget.onRemove,
                    ),
                  ],
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Red minus in a circle — same control as deleting a move.
class RemoveCircleButton extends StatelessWidget {
  const RemoveCircleButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.buttonKey,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Key? buttonKey;

  static const _red = Color(0xFFE53935);

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: buttonKey,
      onPressed: onPressed,
      tooltip: tooltip,
      icon: const Icon(Icons.remove_circle_rounded),
      color: _red,
      iconSize: 22,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 28, height: 28),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        foregroundColor: _red,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Yes / No: does the old inbox already forward to the new address?
class AlreadyForwardsAsk extends StatefulWidget {
  const AlreadyForwardsAsk({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
    this.hideWhenAnswered = false,
  });

  final bool? value;
  final ValueChanged<bool> onChanged;
  final bool compact;
  final bool hideWhenAnswered;

  @override
  State<AlreadyForwardsAsk> createState() => _AlreadyForwardsAskState();
}

class _AlreadyForwardsAskState extends State<AlreadyForwardsAsk> {
  var _editing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.hideWhenAnswered && widget.value != null && !_editing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.value == true
                ? l10n.alreadyForwardsChosenYes
                : l10n.alreadyForwardsChosenNo,
            style: Imoved.quiet.copyWith(fontSize: widget.compact ? 13 : 14),
          ),
          QuietButton(
            key: const Key('already-forwards-change'),
            label: l10n.alreadyForwardsChange,
            onPressed: () => setState(() => _editing = true),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.alreadyForwardsTitle, style: Imoved.label),
        const SizedBox(height: 6),
        Text(
          l10n.alreadyForwardsBody,
          style: Imoved.quiet.copyWith(fontSize: widget.compact ? 13 : 14),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              key: const Key('already-forwards-yes'),
              label: l10n.alreadyForwardsYes,
              selected: widget.value == true,
              onTap: () => widget.onChanged(true),
            ),
            _Choice(
              key: const Key('already-forwards-no'),
              label: l10n.alreadyForwardsNo,
              selected: widget.value == false,
              onTap: () => widget.onChanged(false),
            ),
          ],
        ),
      ],
    );
  }
}

class MailboxAliasAsk extends StatefulWidget {
  const MailboxAliasAsk({
    super.key,
    required this.connectedEmail,
    required this.oldEmail,
    required this.newEmail,
    required this.value,
    required this.onChanged,
  });

  final String connectedEmail;
  final String oldEmail;
  final String newEmail;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  State<MailboxAliasAsk> createState() => _MailboxAliasAskState();
}

class _MailboxAliasAskState extends State<MailboxAliasAsk> {
  var _editing = false;

  void _pick(String role) {
    widget.onChanged(role);
    if (_editing) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connected = widget.connectedEmail.trim();
    if (widget.value != null && !_editing) {
      final chosen = switch (widget.value) {
        'leaving' => l10n.mailboxAliasChosenLeaving(connected),
        'arriving' => l10n.mailboxAliasChosenArriving(connected),
        _ => l10n.mailboxAliasChosenNeither(connected),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chosen, style: Imoved.quiet.copyWith(fontSize: 13)),
          QuietButton(
            key: Key('mailbox-alias-change-$connected'),
            label: l10n.alreadyForwardsChange,
            onPressed: () => setState(() => _editing = true),
          ),
        ],
      );
    }
    final hintEmail = sameMailboxDomain(connected, widget.newEmail)
        ? widget.newEmail
        : sameMailboxDomain(connected, widget.oldEmail)
            ? widget.oldEmail
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.mailboxAliasTitle, style: Imoved.label),
        const SizedBox(height: 6),
        Text(
          l10n.mailboxAliasBody(connected),
          style: Imoved.quiet.copyWith(fontSize: 13),
        ),
        if (hintEmail != null) ...[
          const SizedBox(height: 6),
          Text(
            l10n.mailboxAliasHintSameDomain(connected, hintEmail),
            style: Imoved.label,
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              key: Key('mailbox-alias-leaving-$connected'),
              label: l10n.mailboxAliasLeaving(widget.oldEmail),
              selected: widget.value == 'leaving',
              onTap: () => _pick('leaving'),
            ),
            _Choice(
              key: Key('mailbox-alias-arriving-$connected'),
              label: l10n.mailboxAliasArriving(widget.newEmail),
              selected: widget.value == 'arriving',
              onTap: () => _pick('arriving'),
            ),
            _Choice(
              key: Key('mailbox-alias-none-$connected'),
              label: l10n.mailboxAliasNeither,
              selected: widget.value == 'none',
              onTap: () => _pick('none'),
            ),
          ],
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = Text(label);
    if (selected) {
      return FilledButton(
        onPressed: onTap,
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onTap,
      child: child,
    );
  }
}

/// Caps a card’s list at a usable height and scrolls inside the card.
class CardScroll extends StatefulWidget {
  const CardScroll({
    super.key,
    required this.child,
    this.maxHeight,
  });

  final Widget child;
  final double? maxHeight;

  /// About five to seven rows on a desktop window; shorter on a small pane.
  static double heightFor(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return (height * 0.38).clamp(220.0, 400.0);
  }

  @override
  State<CardScroll> createState() => _CardScrollState();
}

class _CardScrollState extends State<CardScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = widget.maxHeight ?? CardScroll.heightFor(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _controller,
          primary: false,
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: widget.child,
        ),
      ),
    );
  }
}

class _RailMovesList extends StatefulWidget {
  const _RailMovesList({
    required this.runs,
    required this.selectedId,
    required this.today,
    required this.onSelect,
    required this.onRemove,
  });

  final List<MigrationRun> runs;
  final String? selectedId;
  final DateTime today;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;

  @override
  State<_RailMovesList> createState() => _RailMovesListState();
}

class _RailMovesListState extends State<_RailMovesList> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _controller,
        primary: false,
        itemCount: widget.runs.length,
        separatorBuilder: (context, index) => const SizedBox(height: 2),
        itemBuilder: (context, index) {
          final run = widget.runs[index];
          return _MoveTile(
            run: run,
            today: widget.today,
            selected: run.id == widget.selectedId,
            onTap: () => widget.onSelect(run.id),
            onRemove: () => widget.onRemove(run.id),
          );
        },
      ),
    );
  }
}

class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(covariant SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasText = widget.controller.text.isNotEmpty;
    return TextField(
      controller: widget.controller,
      onChanged: widget.onChanged,
      autocorrect: false,
      enableSuggestions: false,
      cursorColor: Imoved.ink,
      style: Imoved.body,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: hasText
            ? IconButton(
                key: const Key('search-clear'),
                tooltip: l10n.clearSearch,
                onPressed: () {
                  widget.controller.clear();
                  widget.onChanged('');
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              )
            : null,
        isDense: true,
      ),
    );
  }
}

/// Date and time a card's background job last finished.
class LastCompletedLine extends StatelessWidget {
  const LastCompletedLine({
    super.key,
    required this.when,
    this.busy = false,
    this.label,
  });

  final DateTime? when;
  final bool busy;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final stamp = when;
    if (stamp == null || busy) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final whenText = l10n.lastCompletedAt(formatDayTime(stamp, locale));
    final job = label?.trim();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8),
      child: Text(
        job == null || job.isEmpty ? whenText : '$job · $whenText',
        key: const Key('last-completed'),
        style: Imoved.quiet.copyWith(fontSize: 13),
      ),
    );
  }
}

/// Live bar for one card. Hidden unless [progress] belongs to [phases].
class CardWorkProgress extends StatelessWidget {
  const CardWorkProgress({
    super.key,
    required this.progress,
    required this.phases,
    this.detail,
    this.mailbox,
  });

  final WorkTick? progress;
  final Set<WorkPhase> phases;
  final String? detail;
  final String? mailbox;

  @override
  Widget build(BuildContext context) {
    final tick = progress;
    if (tick == null ||
        !tick.showsOn(phases, detail: detail, mailbox: mailbox)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: WorkProgressBar(progress: tick),
    );
  }
}

class WorkProgressBar extends StatelessWidget {
  const WorkProgressBar({super.key, required this.progress});

  final WorkTick progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const Key('work-progress'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.workProgressLabel(progress), style: Imoved.label),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress.value,
            minHeight: 8,
            color: Imoved.recorded,
            backgroundColor: Imoved.line,
          ),
        ),
        if (progress.total > 0) ...[
          const SizedBox(height: 6),
          Text(
            l10n.progressCount(progress.done, progress.total),
            style: Imoved.quiet.copyWith(fontSize: 13),
          ),
        ],
        if (progress.mailboxTotal > 1) ...[
          const SizedBox(height: 4),
          Text(
            l10n.progressMailboxCount(
              progress.mailboxIndex,
              progress.mailboxTotal,
            ),
            style: Imoved.quiet.copyWith(fontSize: 13),
          ),
        ],
      ],
    );
  }
}

class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Imoved.muted,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 4, vertical: 8),
        minimumSize: const Size(Imoved.minTap, Imoved.minTap),
        tapTargetSize: MaterialTapTargetSize.padded,
        alignment: AlignmentDirectional.centerStart,
        textStyle: TextStyle(
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily ??
              Imoved.uiFamilyForPlatform,
          fontFamilyFallback: Imoved.uiFallback,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Text(label),
    );
  }
}

class BackToAccounts extends StatelessWidget {
  const BackToAccounts({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextButton(
      onPressed: onBack,
      style: TextButton.styleFrom(
        foregroundColor: Imoved.muted,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 4, vertical: 8),
        minimumSize: const Size(Imoved.minTap, Imoved.minTap),
        tapTargetSize: MaterialTapTargetSize.padded,
        alignment: AlignmentDirectional.centerStart,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_right
                : Icons.chevron_left,
            size: 20,
            color: Imoved.muted,
          ),
          const SizedBox(width: 4),
          Text(l10n.allAccounts),
        ],
      ),
    );
  }
}

/// Wide window: work on the left, walkthrough as a right-hand inspector.
/// Stacks when the content pane is below [Imoved.splitContent], or when the
/// inspector would leave the work column narrower than 360px.
class WorkspaceWithGuide extends StatelessWidget {
  const WorkspaceWithGuide({
    super.key,
    required this.workspace,
    required this.guide,
    this.guideWidth,
  });

  final Widget workspace;
  final Widget guide;
  final double? guideWidth;

  @override
  Widget build(BuildContext context) {
    final inspector = guideWidth ?? Imoved.guideWidth;
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = Imoved.ipadShell ? 40.0 : 32.0;
        // Keep a usable work column. 720px of leftover width would stack
        // the 1240 Partner Center window; 360px still fits account rows.
        const minWorkspace = 360.0;
        final wide = constraints.maxWidth >= Imoved.splitContent &&
            constraints.maxWidth >= inspector + gap + minWorkspace;
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: workspace),
              SizedBox(width: gap),
              SizedBox(width: inspector, child: guide),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            workspace,
            const SizedBox(height: 28),
            guide,
          ],
        );
      },
    );
  }
}

/// Soft canvas behind the main column — depth without card clutter.
class AppCanvas extends StatelessWidget {
  const AppCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.55, -0.85),
          radius: 1.25,
          colors: [
            Color(0xFF1A1712),
            Color(0xFF0C0C0F),
            Imoved.paper,
          ],
          stops: [0, 0.45, 1],
        ),
      ),
      child: child,
    );
  }
}

/// Elevated surface used for walkthroughs, coaches, and notice cards.
class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsetsDirectional.all(18),
    this.accent,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Imoved.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent ?? Imoved.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Mailbox and Settings icons for the compact top bar (drawer layout).
class ShellChromeActions extends StatelessWidget {
  const ShellChromeActions({
    super.key,
    required this.onMailbox,
    required this.onSettings,
  });

  final VoidCallback onMailbox;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ChromeIcon(
          tooltip: l10n.mailbox,
          icon: Icons.mail_outline_rounded,
          onPressed: onMailbox,
        ),
        const SizedBox(width: 4),
        _ChromeIcon(
          tooltip: l10n.settings,
          icon: Icons.tune_rounded,
          onPressed: onSettings,
        ),
      ],
    );
  }
}

/// Top bar when the window is too narrow for the persistent move rail.
class CompactShellBar extends StatelessWidget {
  const CompactShellBar({
    super.key,
    required this.onOpenMoves,
    required this.onMailbox,
    required this.onSettings,
  });

  final VoidCallback onOpenMoves;
  final VoidCallback onMailbox;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF0B0B0E),
        border: Border(bottom: BorderSide(color: Imoved.line)),
      ),
      child: SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
          child: Row(
            children: [
              Tooltip(
                message: l10n.yourMoves,
                child: IconButton(
                  key: const Key('open-moves'),
                  onPressed: onOpenMoves,
                  icon: const Icon(Icons.menu_rounded, size: 22),
                  color: Imoved.muted,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(Imoved.minTap, Imoved.minTap),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Expanded(child: BrandMark(size: 20)),
              ShellChromeActions(onMailbox: onMailbox, onSettings: onSettings),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChromeIcon extends StatelessWidget {
  const _ChromeIcon({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
        color: Imoved.muted,
        hoverColor: Imoved.hover,
        style: IconButton.styleFrom(
          minimumSize: const Size(Imoved.minTap, Imoved.minTap),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}

/// Numbered how-to for laypeople. Highlights the current step.
class WalkthroughPanel extends StatelessWidget {
  const WalkthroughPanel({
    super.key,
    required this.title,
    required this.steps,
    this.compact = false,
  });

  final String title;
  final List<WalkthroughStep> steps;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: EdgeInsetsDirectional.all(compact ? 16 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Imoved.body.copyWith(
              fontSize: compact ? 14 : 15,
              fontWeight: FontWeight.w600,
              color: Imoved.ink,
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          CardScroll(
            maxHeight: CardScroll.heightFor(context) + 80,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0) SizedBox(height: compact ? 10 : 14),
                  _WalkthroughRow(
                    index: i + 1,
                    step: steps[i],
                    compact: compact,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkthroughRow extends StatelessWidget {
  const _WalkthroughRow({
    required this.index,
    required this.step,
    required this.compact,
  });

  final int index;
  final WalkthroughStep step;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = step.current
        ? Imoved.ink
        : step.done
            ? Imoved.recorded
            : Imoved.muted;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 26 : 28,
          height: compact ? 26 : 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: step.current
                ? Imoved.ink
                : step.done
                    ? Imoved.recorded.withValues(alpha: 0.22)
                    : Colors.transparent,
            border: Border.all(
              color: step.current
                  ? Imoved.ink
                  : step.done
                      ? Imoved.recorded
                      : Imoved.line,
            ),
          ),
          child: step.done && !step.current
              ? Icon(Icons.check_rounded, size: compact ? 14 : 16, color: Imoved.recorded)
              : Text(
                  '$index',
                  style: Imoved.label.copyWith(
                    fontSize: compact ? 12 : 13,
                    fontWeight: FontWeight.w600,
                    color: step.current ? Imoved.paper : accent,
                  ),
                ),
        ),
        SizedBox(width: compact ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                step.title,
                style: Imoved.body.copyWith(
                  fontSize: compact ? 14 : 15,
                  fontWeight: FontWeight.w600,
                  color: step.current || step.done ? Imoved.ink : Imoved.muted,
                ),
              ),
              if (step.current || !step.done) ...[
                const SizedBox(height: 4),
                Text(
                  step.body,
                  style: Imoved.quiet.copyWith(
                    fontSize: compact ? 13 : 14,
                    color: step.current ? Imoved.muted : Imoved.muted.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

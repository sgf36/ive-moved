import 'package:flutter/material.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/widgets.dart';

class StartPage extends StatefulWidget {
  const StartPage({
    super.key,
    required this.onStart,
    required this.priceSource,
    this.hero = false,
  });

  final void Function(
    String oldEmail,
    String newEmail, {
    required bool alreadyForwards,
  }) onStart;
  final PriceSource priceSource;

  /// Empty home: slightly larger title. Chrome (rail / compact bar) already
  /// carries the brand — this page does not centre a phone-width column.
  final bool hero;

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  bool? _alreadyForwards;
  String? _reason;

  @override
  void initState() {
    super.initState();
    _old.addListener(_refresh);
    _new.addListener(_refresh);
  }

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    super.dispose();
  }

  void _refresh() => setState(_explain);

  void _explain() {
    final l10n = AppLocalizations.of(context);
    final oldEmail = _old.text.trim();
    final newEmail = _new.text.trim();
    if (oldEmail.isEmpty || newEmail.isEmpty) {
      _reason = null;
      return;
    }
    if (!isEmail(oldEmail) || !isEmail(newEmail)) {
      _reason = l10n.bothNeedAt;
      return;
    }
    if (sameAddress(oldEmail, newEmail)) {
      _reason = l10n.newMustDiffer;
      return;
    }
    _reason = null;
  }

  void _submit() {
    _explain();
    if (_reason != null ||
        _old.text.trim().isEmpty ||
        _new.text.trim().isEmpty) {
      setState(() {});
      return;
    }
    if (_alreadyForwards == null) {
      setState(() => _reason = AppLocalizations.of(context).alreadyForwardsNeedAnswer);
      return;
    }
    widget.onStart(
      _old.text.trim(),
      _new.text.trim(),
      alreadyForwards: _alreadyForwards!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = _reason == null &&
        isEmail(_old.text) &&
        isEmail(_new.text) &&
        !sameAddress(_old.text, _new.text) &&
        _alreadyForwards != null;

    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.whereShouldMailGo,
          style: Imoved.title.copyWith(
            fontSize: widget.hero ? 32 : 28,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.tagline.replaceAll('\n', ' '),
          style: Imoved.quiet.copyWith(fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.whereShouldMailGoBody,
          style: Imoved.quiet.copyWith(fontSize: 15),
        ),
      ],
    );

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabeledField(
          label: l10n.oldAddress,
          hint: 'you@university.edu',
          controller: _old,
          autofocus: true,
          email: true,
          fieldKey: const Key('old-address'),
          onSubmitted: (_) => FocusScope.of(context).nextFocus(),
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: l10n.newAddress,
          hint: 'you@example.com',
          controller: _new,
          email: true,
          action: TextInputAction.done,
          fieldKey: const Key('new-address'),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 22),
        AlreadyForwardsAsk(
          value: _alreadyForwards,
          onChanged: (value) => setState(() {
            _alreadyForwards = value;
            _explain();
          }),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('start-move'),
            onPressed: ready ? _submit : null,
            child: Text(l10n.startThisMove),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _reason ?? l10n.priceSentence(widget.priceSource.formatted),
          style: Imoved.quiet.copyWith(
            color: _reason == null ? Imoved.muted : Imoved.warn,
          ),
        ),
      ],
    );

    final guide = WalkthroughPanel(
      title: l10n.howAMoveWorks,
      steps: buildMoveWalkthrough(
        l10n: l10n,
        phase: GuidePhase.addresses,
      ),
    );

    return WorkspaceWithGuide(
      workspace: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: Imoved.readableColumn),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              intro,
              const SizedBox(height: 32),
              form,
            ],
          ),
        ),
      ),
      guide: guide,
    );
  }
}

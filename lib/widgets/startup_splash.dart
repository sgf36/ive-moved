import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:ive_moved/theme.dart';

/// Full-window intro: the brand mark arrives, then “Moved” literally moves
/// into place (the product metaphor), settles, and yields to the shell.
class StartupSplash extends StatefulWidget {
  const StartupSplash({
    super.key,
    required this.onFinished,
    this.skip = false,
  });

  final VoidCallback onFinished;
  final bool skip;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _exit;

  late final Animation<double> _glow;
  late final Animation<double> _iveOpacity;
  late final Animation<double> _iveLift;
  late final Animation<double> _movedOpacity;
  late final Animation<Offset> _movedSlide;
  late final Animation<double> _movedTilt;
  late final Animation<double> _underline;
  late final Animation<double> _exitFade;
  late final Animation<double> _exitScale;
  late final Animation<Alignment> _exitAlign;

  var _finished = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );

    _glow = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _iveOpacity = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.08, 0.32, curve: Curves.easeOut),
    );
    _iveLift = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.08, 0.36, curve: Curves.easeOutCubic),
      ),
    );
    _movedOpacity = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.28, 0.48, curve: Curves.easeOut),
    );
    // Far travel + soft overshoot so the motion is impossible to miss.
    _movedSlide = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(begin: const Offset(-2.4, 0.12), end: const Offset(0.08, -0.02))
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 72,
      ),
      TweenSequenceItem(
        tween: Tween(begin: const Offset(0.08, -0.02), end: Offset.zero)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 28,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.28, 0.72),
      ),
    );
    _movedTilt = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: -0.12, end: 0.04)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 70,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.04, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.28, 0.72),
      ),
    );
    _underline = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.62, 0.88, curve: Curves.easeOutCubic),
    );
    _exitFade = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _exit, curve: Curves.easeInCubic),
    );
    _exitScale = Tween<double>(begin: 1, end: 0.42).animate(
      CurvedAnimation(parent: _exit, curve: Curves.easeInCubic),
    );
    _exitAlign = AlignmentTween(
      begin: Alignment.center,
      end: const Alignment(-0.86, -0.78),
    ).animate(
      CurvedAnimation(parent: _exit, curve: Curves.easeInOutCubic),
    );

    if (widget.skip) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _complete());
      return;
    }
    _intro.forward().whenComplete(_beginExit);
  }

  Future<void> _beginExit() async {
    if (!mounted || _finished) return;
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted || _finished) return;
    await _exit.forward();
    _complete();
  }

  void _complete() {
    if (_finished) return;
    _finished = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _intro.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.skip) {
      return const ColoredBox(color: Imoved.paper);
    }
    return AnimatedBuilder(
      animation: Listenable.merge([_intro, _exit]),
      builder: (context, child) {
        return ColoredBox(
          color: Imoved.paper,
          child: Opacity(
            opacity: _exitFade.value.clamp(0.0, 1.0),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Opacity(
                    opacity: (0.38 * _glow.value).clamp(0.0, 1.0),
                    child: Container(
                      width: 520,
                      height: 520,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Color(0x66C6A36A),
                            Color(0x22C6A36A),
                            Color(0x00C6A36A),
                          ],
                          stops: [0, 0.45, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: _exitAlign.value,
                  child: Transform.scale(
                    scale: _exitScale.value,
                    child: _MovingBrand(
                      iveOpacity: _iveOpacity.value,
                      iveLift: _iveLift.value,
                      movedOpacity: _movedOpacity.value,
                      movedSlide: _movedSlide.value,
                      movedTilt: _movedTilt.value,
                      underline: _underline.value,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MovingBrand extends StatelessWidget {
  const _MovingBrand({
    required this.iveOpacity,
    required this.iveLift,
    required this.movedOpacity,
    required this.movedSlide,
    required this.movedTilt,
    required this.underline,
  });

  final double iveOpacity;
  final double iveLift;
  final double movedOpacity;
  final Offset movedSlide;
  final double movedTilt;
  final double underline;

  @override
  Widget build(BuildContext context) {
    final base = Imoved.display(size: 78, height: 0.98);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Transform.translate(
          offset: Offset(0, iveLift),
          child: Opacity(
            opacity: iveOpacity.clamp(0.0, 1.0),
            child: Text("I've", style: base),
          ),
        ),
        Transform.translate(
          offset: Offset(movedSlide.dx * 140, movedSlide.dy * 56),
          child: Transform.rotate(
            angle: movedTilt,
            alignment: AlignmentDirectional.centerStart,
            child: Opacity(
              opacity: movedOpacity.clamp(0.0, 1.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Moved',
                    style: base.copyWith(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 210,
                    height: 3,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: underline.clamp(0.0, 1.0),
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            gradient: const LinearGradient(
                              colors: [
                                Imoved.recorded,
                                Color(0x00C6A36A),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

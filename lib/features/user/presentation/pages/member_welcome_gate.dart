import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/mobile_user_model.dart';
import '../../data/services/mobile_profile_api_service.dart';
import 'user_profile_sheet.dart';

typedef _Greeting = ({String name, String? avatarUrl});

class MemberWelcomeGate extends StatefulWidget {
  const MemberWelcomeGate({
    super.key,
    required this.user,
    required this.service,
    required this.enabled,
    required this.child,
  });

  final MobileUserModel user;
  final MobileProfileApiService service;
  final bool enabled;
  final Widget child;

  @override
  State<MemberWelcomeGate> createState() => _MemberWelcomeGateState();
}

class _MemberWelcomeGateState extends State<MemberWelcomeGate>
    with WidgetsBindingObserver {
  bool _running = false;
  int? _setupOfferedTo;
  ({int user, DateTime day})? _checked;
  List<_Greeting> _pendingGreetings = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant MemberWelcomeGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id) {
      _setupOfferedTo = null;
      _checked = null;
      _pendingGreetings = const [];
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get _canPresent =>
      mounted && widget.enabled && (ModalRoute.of(context)?.isCurrent ?? true);

  void _schedule() {
    if (_running || !_canPresent) return;
    final user = widget.user;
    if (user.id <= 0) return;
    final key = (user: user.id, day: DateUtils.dateOnly(DateTime.now()));
    final offerSetup = user.profileSetupPending && _setupOfferedTo != user.id;
    if (!offerSetup && _checked == key && _pendingGreetings.isEmpty) return;

    _running = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!_canPresent || widget.user.id != user.id) return;
        if (offerSetup) {
          _setupOfferedTo = user.id;
          await showMemberOnboarding(context, user, widget.service);
        }
        if (!mounted ||
            !_canPresent ||
            context.read<ContextCubit>().state.context?.user.id != user.id) {
          return;
        }
        if (_checked != key) {
          final greetings = await widget.service.claimBirthdayGreetings();
          if (!mounted || widget.user.id != user.id) return;
          _checked = key;
          _pendingGreetings = greetings;
        }
        if (mounted && _canPresent && _pendingGreetings.isNotEmpty) {
          final greetings = _pendingGreetings;
          _pendingGreetings = const [];
          await showDialog<void>(
            context: context,
            builder: (context) => Theme(
              data: PulseTheme.build(Theme.of(context).brightness),
              child: _BirthdayDialog(greetings: greetings),
            ),
          );
        }
      } catch (_) {
        // The welcome check is independent of the member's access to the app.
      } finally {
        _running = false;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    _schedule();
    return widget.child;
  }
}

class _BirthdayDialog extends StatefulWidget {
  const _BirthdayDialog({required this.greetings});

  final List<_Greeting> greetings;

  @override
  State<_BirthdayDialog> createState() => _BirthdayDialogState();
}

class _BirthdayDialogState extends State<_BirthdayDialog>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = 1;
    } else if (_animation.isDismissed) {
      _animation.forward();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final headingGradient = PulseTheme.headingGradient(theme.brightness);
    final multiple = widget.greetings.length > 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          clipBehavior: Clip.antiAlias,
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.85),
                  radius: 1.15,
                  colors: [
                    Color.alphaBlend(
                      colors.tertiary.withValues(alpha: .18),
                      colors.surface,
                    ),
                    colors.surface,
                  ],
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.tertiaryContainer,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.cake_outlined,
                            color: colors.onTertiaryContainer,
                            size: 23,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const PulseGradientHeading(
                      prefix: 'Joyeux',
                      accent: 'anniversaire !',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!multiple) ...[
                          PositionedDirectional(
                            start: 5,
                            top: 16,
                            child: Icon(
                              Icons.auto_awesome,
                              color: colors.tertiary,
                              size: 31,
                            ),
                          ),
                          PositionedDirectional(
                            end: 9,
                            top: 58,
                            child: Icon(
                              Icons.star_rounded,
                              color: colors.primary,
                              size: 24,
                            ),
                          ),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            runSpacing: 14,
                            spacing: 10,
                            children: [
                              for (final greeting in widget.greetings)
                                SizedBox(
                                  width: multiple ? 122 : 170,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: headingGradient,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: colors.surface,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(3),
                                              child: MemberAvatar(
                                                url: greeting.avatarUrl,
                                                name: greeting.name,
                                                radius: multiple ? 32 : 46,
                                                fallbackGradient:
                                                    PulseTheme.gradient,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        greeting.name.isEmpty
                                            ? 'Un membre du club'
                                            : greeting.name,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Text(
                      multiple
                          ? 'Tout le club vous souhaite une très belle journée !'
                          : 'Tout le club te souhaite une très belle journée !',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Continuer'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _BirthdayConfetti(_animation)),
          ),
        ),
      ],
    );
  }
}

class _BirthdayConfetti extends CustomPainter {
  _BirthdayConfetti(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const _colors = [
    Color(0xFF32DDC1),
    Color(0xFF528EFF),
    Color(0xFFB084FF),
    Color(0xFFFF63A5),
    Color(0xFFFFD05B),
    Color(0xFFFF995C),
    Color(0xFF73DC83),
  ];

  static final _pieces = List.generate(82, (index) {
    final random = math.Random(730 + index);
    return (
      side: index.isEven ? 1.0 : -1.0,
      height: random.nextDouble() * .19,
      spread: .15 + random.nextDouble() * .77,
      fall: .29 + random.nextDouble() * .79,
      spin: 3 + random.nextDouble() * 8,
      width: 3 + random.nextDouble() * 5,
      delay: random.nextDouble() * .18,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final time = animation.value;
    if (time <= 0 || time >= 1) return;
    final paint = Paint();

    for (var index = 0; index < _pieces.length; index++) {
      final piece = _pieces[index];
      final t = (time - piece.delay) / (1 - piece.delay);
      if (t <= 0) continue;
      final travel = 1 - math.pow(1 - t, 3);
      final x =
          size.width *
          (.5 - piece.side * .49 + piece.side * piece.spread * travel);
      final y =
          size.height * (.10 + piece.height - .32 * t + piece.fall * t * t);
      final alpha = math.min(1.0, (1 - t) * 2.65);
      paint.color = _colors[index % _colors.length].withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(index + t * piece.spin * piece.side);
      switch (index % 3) {
        case 0:
          canvas.drawCircle(Offset.zero, piece.width * .42, paint);
        case 1:
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: piece.width,
              height: piece.width * 1.7,
            ),
            paint,
          );
        default:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: piece.width,
                height: piece.width * 1.55,
              ),
              const Radius.circular(1.5),
            ),
            paint,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BirthdayConfetti oldDelegate) =>
      oldDelegate.animation != animation;
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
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
    duration: const Duration(milliseconds: 1550),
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
    final colors = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        AlertDialog(
          scrollable: true,
          title: const Text(
            'Joyeux anniversaire !',
            textAlign: TextAlign.center,
          ),
          content: SizedBox(
            width: 310,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final greeting in widget.greetings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      children: [
                        MemberAvatar(
                          url: greeting.avatarUrl,
                          name: greeting.name,
                          radius: 34,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          greeting.name.isEmpty
                              ? 'Un membre du club'
                              : greeting.name,
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                const Text(
                  'Tout le club te souhaite une très belle journée !',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Continuer'),
            ),
          ],
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _BirthdayConfetti(_animation, [
                colors.primary,
                colors.secondary,
                colors.tertiary,
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

class _BirthdayConfetti extends CustomPainter {
  _BirthdayConfetti(this.animation, this.colors) : super(repaint: animation);

  final Animation<double> animation;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1) return;
    final paint = Paint();
    for (var index = 0; index < 38; index++) {
      final drift = ((index * 17) % 29 - 14) * t;
      final x = size.width * ((index * 31 % 101) / 100) + drift;
      final y = (t * (size.height + 100) * (0.65 + index % 7 / 10)) - 65;
      paint.color = colors[index % colors.length].withValues(
        alpha: math.min(1.0, (1 - t) * 2),
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(index + t * 5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3, -5, 6, 10),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BirthdayConfetti oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.colors != colors;
}

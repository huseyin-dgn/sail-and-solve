// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_game_art.dart';
import 'harbor_scene_style.dart';

/// Short, presentation-only arrival. It owns a single ticker, disposes it on
/// route replacement, and never issues a GameEngine command.
class HarborArrivalOverlay extends StatefulWidget {
  const HarborArrivalOverlay({
    required this.title,
    required this.challenge,
    required this.skipLabel,
    required this.onComplete,
    super.key,
  });
  final String title, challenge, skipLabel;
  final VoidCallback onComplete;

  @override
  State<HarborArrivalOverlay> createState() => _HarborArrivalOverlayState();
}

class _HarborArrivalOverlayState extends State<HarborArrivalOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  bool _started = false, _finished = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _motion.addStatusListener(_status);
  }

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.completed) _finish();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _finished) return;
      if (reduce) {
        _finish();
      } else {
        _motion.forward();
      }
    });
  }

  void _finish() {
    if (!mounted || _finished) return;
    _finished = true;
    _motion.stop();
    widget.onComplete();
  }

  @override
  void dispose() {
    _motion.removeStatusListener(_status);
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '${widget.title}. ${widget.challenge}',
    child: Listener(
      behavior: HitTestBehavior.opaque,
      child: Material(
        color: const Color(0x990B344D),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(child: HarborScenePanel(
              title: widget.title,
              emblem: Icons.sailing_rounded,
              child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.challenge, textAlign: TextAlign.center,
                    style: const TextStyle(color: harborInk, fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  SizedBox(height: 76, child: ClipRect(child: AnimatedBuilder(
                    animation: _motion,
                    child: const Row(children: [
                      Expanded(child: HarborArt('locomotive')),
                      Expanded(child: HarborArt('pro04_ref_boat_blue')),
                    ]),
                    builder: (context, child) => Transform.translate(
                      offset: Offset(-55 * (1 - Curves.easeOutCubic.transform(_motion.value)), 0),
                      child: child),
                  ))),
                  const SizedBox(height: 8),
                  HarborSceneAction(actionKey: const ValueKey('pro04-skip-arrival'),
                    label: widget.skipLabel, primary: true, onPressed: _finish),
                ],
              ),
            )),
          ),
        ),
      ),
    ),
  );
}

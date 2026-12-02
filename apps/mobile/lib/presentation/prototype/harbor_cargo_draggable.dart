// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';

/// One envelope per gesture, surviving parent rebuilds. End callbacks must use
/// the starting controller/ticket even if selection, focus or session changes.
class HarborCargoDraggable extends StatefulWidget {
  const HarborCargoDraggable({
    required this.drag,
    required this.cargoId,
    required this.canDrag,
    required this.feedback,
    required this.child,
    this.childWhenDragging,
    this.onInvalid,
    super.key,
  });
  final HarborDragController drag;
  final EntityId? cargoId;
  final bool canDrag;
  final Widget feedback, child;
  final Widget? childWhenDragging;
  final VoidCallback? onInvalid;
  @override
  State<HarborCargoDraggable> createState() => _HarborCargoDraggableState();
}

class _HarborCargoDraggableState extends State<HarborCargoDraggable> {
  HarborDragPayload _payload = HarborDragPayload();
  HarborDragController? _owner;
  HarborDragTicket? _ticket;
  @override
  Widget build(BuildContext context) => LongPressDraggable<HarborDragPayload>(
    data: _payload,
    delay: const Duration(milliseconds: 180),
    maxSimultaneousDrags: widget.canDrag ? 1 : 0,
    hapticFeedbackOnStart: false,
    onDragStarted: () {
      _owner = widget.drag;
      _ticket = widget.cargoId == null ? null : _owner!.begin(widget.cargoId!);
      _payload.ticket = _ticket;
    },
    onDragEnd: (details) {
      final owner = _owner, ticket = _ticket;
      if (!details.wasAccepted &&
          ticket != null &&
          identical(owner?.active, ticket)) {
        widget.onInvalid?.call();
      }
      owner?.cancel(ticket);
      if (mounted)
        setState(() {
          _payload = HarborDragPayload();
          _owner = null;
          _ticket = null;
        });
    },
    feedback: widget.feedback,
    childWhenDragging: widget.childWhenDragging,
    child: widget.child,
  );
}

import 'package:flutter/widgets.dart';

import '../../application/harbor_session.dart';
import 'dense_harbor_screen.dart';
import 'legacy_harbor_prototype_screen.dart';

/// PRO-02 is the default; the validated PRO-01 scene remains explicitly available.
class HarborPrototypeScreen extends StatelessWidget {
  const HarborPrototypeScreen({this.session, this.classic = false, super.key});
  final HarborSession? session;
  final bool classic;
  @override
  Widget build(BuildContext context) => classic
      ? LegacyHarborPrototypeScreen(session: session)
      : DenseHarborScreen(session: session, developmentTools: true);
}

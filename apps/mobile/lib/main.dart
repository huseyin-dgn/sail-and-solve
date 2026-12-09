import 'package:flutter/widgets.dart';

import 'presentation/app.dart';

export 'presentation/app.dart' show SailAndSolveApp;

void main() => runApp(
  const SailAndSolveApp(splashMinimumDuration: Duration(milliseconds: 2500)),
);

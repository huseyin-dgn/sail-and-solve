import 'package:flutter/widgets.dart';

import 'phone_orientation_policy.dart';
import 'presentation/app.dart';

export 'presentation/app.dart' show SailAndSolveApp;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  await PhoneOrientationPolicy(binding).initialize();
  runApp(
    const SailAndSolveApp(splashMinimumDuration: Duration(milliseconds: 2500)),
  );
}

import 'package:flutter/widgets.dart';

void main() {
  runApp(const SailAndSolveApp());
}

class SailAndSolveApp extends StatelessWidget {
  const SailAndSolveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Sail & Solve',
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: Center(
            child: Text(
              'Sail & Solve',
              style: TextStyle(color: Color(0xFF000000), fontSize: 24),
            ),
          ),
        );
      },
    );
  }
}

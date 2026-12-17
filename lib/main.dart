import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/widgets.dart';
import 'features/app_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const DairyTrackApp());
}

class DairyTrackApp extends StatelessWidget {
  const DairyTrackApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DairyTrack',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AppGate(),
      );
}

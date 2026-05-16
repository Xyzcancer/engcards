import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/language_cards/presentation/cards/widgets/fire_icon.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Lock to portrait — the card stack + fire strip layout is designed
  // for a tall narrow viewport, and landscape would distort gestures.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Compile + cache the fragment shader before the first frame so the
  // initial paint of the bottom fire strip doesn't stall the UI.
  await FireIcon.precompile();
  runApp(const ProviderScope(child: App()));
}

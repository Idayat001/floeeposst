import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'audio/sfx.dart';
import 'data/levels.dart';
import 'state/progress.dart';
import 'state/settings.dart';
import 'ui/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['AsapCondensed'], ofl);
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await bootstrap();
  runApp(const FloePostApp());
}

/// Loads everything the app needs before the first frame (also used by tests).
Future<void> bootstrap() async {
  await Settings.instance.load();
  await Progress.instance.load();
  await LevelRepo.load();
  await Sprites.load();
  if (!kIsWeb) {
    await Sfx.init();
  } else {
    // On the web, audio pools are created lazily after the first tap.
    Sfx.init();
  }
}

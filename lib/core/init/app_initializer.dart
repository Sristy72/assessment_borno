import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../di/service_locator.dart';
import '../network/services/connectivity_service.dart';
import 'hive_intialization.dart';

class AppInitializer {
  static Future<void> initializeApp() async {
    WidgetsFlutterBinding.ensureInitialized();

    PaintingBinding.instance.imageCache.maximumSize = 100;
    PaintingBinding.instance.imageCache.maximumSizeBytes = 100 << 20;

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    await ConnectivityService.instance.initialize();
    await HiveInitialization.initHive();

    setupServiceLocator();
  }
}

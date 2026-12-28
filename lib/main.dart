import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'core/init/app_initializer.dart';
import 'core/theme/app_theme.dart';
import 'features/splash_screen/screens/splash_screen.dart';

Future<void> main() async {
  await AppInitializer.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Borno Learn',
      theme: AppTheme.light,
      home: const SplashScreen(),
    );
  }
}

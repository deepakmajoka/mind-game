import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/services/ad_service.dart';
import 'core/services/feedback_service.dart';
import 'core/services/storage_service.dart';
import 'core/theme/app_theme.dart';
import 'screens/home_dashboard.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.background,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    final storage = await StorageService.init();
    final feedback = FeedbackService(storage);
    final ads = AdService(storage);
    unawaited(ads.init());

    runApp(
      ReflexBrainAgeApp(
        storage: storage,
        feedback: feedback,
        ads: ads,
      ),
    );
  }, (error, stack) {
    // Gracefully absorb non-fatal offline font fetch errors when running 100% offline.
    debugPrint('Handled async error: $error');
  });
}

/// Root application widget for Reflex & Brain Age.
class ReflexBrainAgeApp extends StatelessWidget {
  const ReflexBrainAgeApp({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Brain Age & Puzzles',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: HomeDashboard(
        storage: storage,
        feedback: feedback,
        ads: ads,
      ),
    );
  }
}
